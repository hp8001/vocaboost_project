import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/constants/pronunciation_constants.dart';
import '../domain/speech_recognition_result.dart';
import '../domain/speech_recognition_service.dart';

/// Ánh xạ kết quả nhận diện của plugin `speech_to_text` 7.5.0 →
/// [SpeechRecognitionOutcome] (hàm thuần, unit test được).
///
/// Quy ước của plugin 7.5.0 (speech_recognition_result.dart):
/// - `SpeechRecognitionWords.missingConfidence == -1` → thiết bị không hỗ trợ
///   confidence (khi đó [hasConfidenceRating] == false).
/// - Khi không có rating, giá trị confidence của plugin là -1 — KHÔNG lưu -1
///   vào [SpeechRecognitionSuccess.confidence] (để null; controller P9-3 sẽ
///   truyền `confidence ?? 0` vào evaluateConfidenceGate).
SpeechRecognitionOutcome mapSpeechResultToOutcome(
  String words,
  double confidence,
  bool hasConfidenceRating,
) {
  if (words.trim().isEmpty) return const SpeechRecognitionOutcome.noSpeech();
  return SpeechRecognitionOutcome.success(
    recognizedWords: words,
    confidence: hasConfidenceRating ? confidence : null,
    hasConfidenceRating: hasConfidenceRating,
  );
}

/// Ánh xạ mã lỗi của plugin `speech_to_text` 7.5.0 → [SpeechRecognitionOutcome]
/// (hàm thuần, unit test được).
///
/// Mã lỗi lấy từ source plugin 7.5.0 (speech_to_text.dart — doc của typedef
/// [SpeechErrorListener]) và Android native (SpeechToTextPlugin.kt):
/// - `error_permission` → [SpeechRecognitionOutcome.permissionDenied].
/// - `error_no_match` / `error_speech_timeout` → không nghe thấy/không khớp →
///   [SpeechRecognitionOutcome.noSpeech].
/// - `error_language_not_supported` / `error_language_unavailable` →
///   [SpeechRecognitionOutcome.localeUnavailable] (engine thiếu locale).
/// - `error_speech_recognizer_disabled` (iOS) → dịch vụ không khả dụng →
///   [SpeechRecognitionOutcome.unavailable].
/// - Còn lại (audio/client/network/server/busy/too-many/unknown…) →
///   [SpeechRecognitionOutcome.failure] kèm mã lỗi.
SpeechRecognitionOutcome mapSpeechErrorToOutcome(String errorCode) {
  switch (errorCode) {
    case 'error_permission':
      return const SpeechRecognitionOutcome.permissionDenied();
    case 'error_no_match':
    case 'error_speech_timeout':
      return const SpeechRecognitionOutcome.noSpeech();
    case 'error_language_not_supported':
    case 'error_language_unavailable':
      return const SpeechRecognitionOutcome.localeUnavailable();
    case 'error_speech_recognizer_disabled':
      return const SpeechRecognitionOutcome.unavailable();
    default:
      return SpeechRecognitionOutcome.failure(errorCode);
  }
}

/// Kiểm tra [target] có nằm trong [localeIds] hay không, dung thứ với:
/// - dấu phân cách `-` / `_` (Android trả `en_US`, iOS có thể trả `en-US`);
/// - hoa/thường (so sánh lowercase).
///
/// Hàm thuần top-level — tách để unit test không cần plugin.
bool containsLocale(Iterable<String> localeIds, String target) {
  final normalized = target.toLowerCase().replaceAll('-', '_');
  for (final id in localeIds) {
    if (id.toLowerCase().replaceAll('-', '_') == normalized) return true;
  }
  return false;
}

/// Cài đặt [SpeechRecognitionService] dùng plugin `speech_to_text` (7.5.0).
///
/// Tất cả lời gọi tới platform channel đều bọc try/catch để không crash app khi
/// plugin chưa sẵn sàng (giống FlutterTtsService). localeId ÉP `en_US` — nếu
/// engine không có en_US → [SpeechRecognitionOutcome.localeUnavailable], KHÔNG
/// tự rơi về locale mặc định của máy.
class SpeechToTextService implements SpeechRecognitionService {
  SpeechToTextService({SpeechToText? speech})
      : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;

  bool _initialized = false;
  bool _available = false;

  /// Completer của lượt nghe đang chờ (null khi không có lượt nào).
  Completer<SpeechRecognitionOutcome>? _pending;

  /// Id phiên hiện tại. Mọi callback của plugin (onResult/onError/onStatus) đều
  /// được lọc theo [activeSessionId] để callback muộn của lượt cũ không thể hoàn
  /// tất lượt mới (mọi sự kiện cùng isolate được chuyển đúng thứ tự FIFO nên
  /// sau khi lượt cũ xong, các sự kiện còn lại đã được tiêu thụ trước khi lượt
  /// mới bắt đầu).
  int _sessionId = 0;
  int _activeSessionId = 0;

  Timer? _defensiveTimer;

  @override
  Future<SpeechRecognitionOutcome> listenOnce() async {
    if (_pending != null) {
      return const SpeechRecognitionOutcome.failure(
        'Đang nghe — lượt trước chưa kết thúc.',
      );
    }

    final readiness = await _ensureReady();
    if (readiness != null) return readiness;

    final sessionId = ++_sessionId;
    _activeSessionId = sessionId;
    final completer = Completer<SpeechRecognitionOutcome>();
    _pending = completer;

    try {
      await _speech.listen(
        onResult: (result) => _handleResult(sessionId, result),
        listenOptions: SpeechListenOptions(
          partialResults: false,
          cancelOnError: true,
          listenMode: ListenMode.confirmation,
          pauseFor: PronunciationConstants.maxSilenceDuration,
          listenFor: PronunciationConstants.maxListeningDuration,
          localeId: PronunciationConstants.speechLocaleId,
        ),
      );
    } catch (e) {
      _complete(sessionId, _mapListenException(e));
    }

    // Timer phòng vệ: không treo Future nếu plugin không bao giờ gọi lại.
    // Thời lượng lấy từ PronunciationConstants (không số ma thuật).
    // Chỉ tạo timer khi lượt CHƯA hoàn tất (nếu plugin đã gọi callback đồng
    // bộ ngay trong listen() thì không cần).
    if (_pending != null && !_pending!.isCompleted) {
      _defensiveTimer = Timer(
        PronunciationConstants.maxListeningDuration +
            PronunciationConstants.sttDefensiveTimeoutBuffer,
        () => _complete(
          sessionId,
          const SpeechRecognitionOutcome.failure(
            'Hết thời gian chờ kết quả nhận dạng giọng nói.',
          ),
        ),
      );
    }

    return completer.future;
  }

  Future<SpeechRecognitionOutcome?> _ensureReady() async {
    try {
      if (!_initialized) {
        // initialize() tự xin quyền micro nếu chưa được cấp.
        _available = await _speech.initialize(
          onError: _onError,
          onStatus: _onStatus,
        );
        // Chỉ ghi nhận đã khởi tạo khi thành công. Nếu thất bại, lượt
        // listenOnce sau sẽ thử initialize lại (người dùng cấp quyền micro
        // trong Cài đặt rồi quay lại vẫn dùng được).
        if (_available) {
          _initialized = true;
        }
      }
      if (!_available) {
        final hasPerm = await _speech.hasPermission;
        return hasPerm
            ? const SpeechRecognitionOutcome.unavailable()
            : const SpeechRecognitionOutcome.permissionDenied();
      }
    } catch (e) {
      return SpeechRecognitionOutcome.failure('Khởi tạo STT thất bại: $e');
    }

    try {
      final locales = await _speech.locales();
      final ids = [for (final locale in locales) locale.localeId];
      if (!containsLocale(ids, PronunciationConstants.speechLocaleId)) {
        return const SpeechRecognitionOutcome.localeUnavailable();
      }
    } catch (e) {
      return SpeechRecognitionOutcome.failure(
        'Không đọc được danh sách locale STT: $e',
      );
    }

    return null;
  }

  void _handleResult(int sessionId, SpeechRecognitionResult result) {
    if (kDebugMode) {
      debugPrint(
        'SpeechToText.onResult: final=${result.finalResult} '
        'chars=${result.recognizedWords.length} '
        '@ ${DateTime.now().toIso8601String()}',
      );
    }
    // partialResults=false → chỉ nhận kết quả final; chặn partial/trung gian.
    if (!result.finalResult) return;
    _complete(
      sessionId,
      mapSpeechResultToOutcome(
        result.recognizedWords,
        result.confidence,
        result.hasConfidenceRating,
      ),
    );
  }

  void _onError(SpeechRecognitionError error) {
    if (kDebugMode) {
      debugPrint(
        'SpeechToText.onError: code="${error.errorMsg}" '
        '@ ${DateTime.now().toIso8601String()}',
      );
    }
    _complete(_activeSessionId, mapSpeechErrorToOutcome(error.errorMsg));
  }

  void _onStatus(String status) {
    if (kDebugMode) {
      debugPrint(
        'SpeechToText.onStatus: "$status" @ ${DateTime.now().toIso8601String()}',
      );
    }
    // 'done' mà vẫn chưa có kết quả → không nghe thấy lời nói.
    if (status == 'done') {
      _complete(_activeSessionId, const SpeechRecognitionOutcome.noSpeech());
    }
  }

  void _complete(int sessionId, SpeechRecognitionOutcome outcome) {
    if (_pending == null || sessionId != _sessionId) return;
    final completer = _pending;
    _pending = null;
    _activeSessionId = 0;
    _defensiveTimer?.cancel();
    _defensiveTimer = null;
    // Completer chỉ được hoàn tất MỘT lần.
    if (!completer!.isCompleted) completer.complete(outcome);
  }

  SpeechRecognitionOutcome _mapListenException(Object error) {
    String message;
    if (error is SpeechToTextNotInitializedException) {
      message = 'Chưa khởi tạo được nhận dạng giọng nói.';
    } else if (error is ListenFailedException) {
      message = error.message ?? 'Lỗi khi bắt đầu lượt nghe.';
    } else {
      message = error.toString();
    }
    return SpeechRecognitionOutcome.failure(message);
  }

  @override
  Future<void> cancel() async {
    try {
      await _speech.cancel();
    } catch (e) {
      if (kDebugMode) debugPrint('SpeechToTextService.cancel: $e');
    }
    _complete(_activeSessionId, const SpeechRecognitionOutcome.noSpeech());
  }

  @override
  Future<void> dispose() async {
    _defensiveTimer?.cancel();
    _defensiveTimer = null;
    try {
      await _speech.cancel();
    } catch (e) {
      if (kDebugMode) debugPrint('SpeechToTextService.dispose: $e');
    }
    _complete(
      _activeSessionId,
      const SpeechRecognitionOutcome.failure('Dịch vụ nhận dạng đã bị hủy.'),
    );
  }
}

/// Provider Riverpod (theo mẫu provider TTS hiện có — xem
/// vocabulary_providers.dart: `ttsServiceProvider`). Dispose đúng: hủy lượt
/// nghe + timer khi provider bị hủy.
final speechRecognitionServiceProvider = Provider<SpeechRecognitionService>(
  (ref) {
    final service = SpeechToTextService();
    ref.onDispose(() => unawaited(service.dispose()));
    return service;
  },
);


