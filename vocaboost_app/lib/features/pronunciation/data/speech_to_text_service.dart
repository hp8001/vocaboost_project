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

/// Engine STT nội bộ (interface mỏng) — bọc plugin `speech_to_text` 7.5.0.
///
/// Tách interface để [SpeechToTextService] test được với fake engine mà không
/// cần chạm MethodChannel của plugin (P9-3c). Signature bám đúng source plugin
/// 7.5.0: initialize/hasPermission/locales/listen/cancel.
abstract interface class SttEngine {
  /// Khởi tạo dịch vụ (có thể hiện hộp xin quyền micro). Trả true nếu sẵn sàng.
  Future<bool> initialize({
    required void Function(SpeechRecognitionError error) onError,
    required void Function(String status) onStatus,
  });

  /// Đã cấp quyền micro chưa (không hiện hộp thoại).
  Future<bool> get hasPermission;

  /// Danh sách locale engine hỗ trợ.
  Future<List<LocaleName>> locales();

  /// Bắt đầu một lượt nghe. Kết quả đến qua [onResult]; lỗi/trạng thái qua
  /// các listener đã đăng ký lúc [initialize].
  Future<void> listen({
    required void Function(SpeechRecognitionResult result) onResult,
    required SpeechListenOptions listenOptions,
  });

  /// Hủy lượt nghe hiện tại (nếu có).
  Future<void> cancel();
}

/// Bộ chuyển cho plugin thật `speech_to_text`.
class SpeechToTextEngine implements SttEngine {
  SpeechToTextEngine({SpeechToText? speech})
      : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;

  @override
  Future<bool> initialize({
    required void Function(SpeechRecognitionError error) onError,
    required void Function(String status) onStatus,
  }) =>
      _speech.initialize(onError: onError, onStatus: onStatus);

  @override
  Future<bool> get hasPermission => _speech.hasPermission;

  @override
  Future<List<LocaleName>> locales() => _speech.locales();

  @override
  Future<void> listen({
    required void Function(SpeechRecognitionResult result) onResult,
    required SpeechListenOptions listenOptions,
  }) async {
    await _speech.listen(onResult: onResult, listenOptions: listenOptions);
  }

  @override
  Future<void> cancel() => _speech.cancel();
}

/// Cài đặt [SpeechRecognitionService] dùng plugin `speech_to_text` (7.5.0).
///
/// Tất cả lời gọi tới platform channel đều bọc try/catch để không crash app khi
/// plugin chưa sẵn sàng (giống FlutterTtsService). localeId ÉP `en_US` — nếu
/// engine không có en_US → [SpeechRecognitionOutcome.localeUnavailable], KHÔNG
/// tự rơi về locale mặc định của máy.
class SpeechToTextService implements SpeechRecognitionService {
  SpeechToTextService({SttEngine? engine})
      : _engine = engine ?? SpeechToTextEngine();

  final SttEngine _engine;

  bool _initialized = false;
  bool _available = false;

  /// Future của lời gọi `initialize` đang chờ (nếu có). Dùng lại để KHÔNG gọi
  /// `initialize` nhiều lần song song khi nó chưa trả về; kết quả đến muộn của
  /// lần đã hết giờ không được ghi đè trạng thái của lượt mới.
  Future<bool>? _initializeFuture;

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
  Timer? _noResponseTimer;

  @override
  Future<SpeechRecognitionOutcome> listenOnce() async {
    if (_pending != null) {
      return const SpeechRecognitionOutcome.failure(
        'Đang nghe — lượt trước chưa kết thúc.',
      );
    }

    // Tạo lượt NGAY đầu hàm (trước _ensureReady) để cancel()/dispose() luôn
    // hoàn tất được lượt ở MỌI thời điểm (kể cả khi kẹt ở initialize).
    final sessionId = ++_sessionId;
    _activeSessionId = sessionId;
    final completer = Completer<SpeechRecognitionOutcome>();
    _pending = completer;

    try {
      final readiness = await _ensureReady();
      if (readiness != null) {
        _complete(sessionId, readiness);
      } else if (_isActive(sessionId, completer)) {
        // Lượt vẫn còn hiệu lực → bắt đầu nghe; nếu đã bị hủy trong lúc
        // chờ sẵn sàng thì không gọi listen.
        await _startListening(sessionId, completer);
      }
    } catch (e) {
      _complete(sessionId, _mapListenException(e));
    }
    return completer.future;
  }

  Future<SpeechRecognitionOutcome?> _ensureReady() async {
    try {
      if (!_initialized) {
        _logStep('initialize', 'start');
        try {
          // Dùng lại Future đang chờ nếu có — tránh initialize song song; kết
          // quả đến muộn của lần đã hết giờ không ghi đè trạng thái lượt mới.
          _initializeFuture ??= _engine.initialize(
            onError: _onError,
            onStatus: _onStatus,
          );
          _available = await _initializeFuture!
              .timeout(PronunciationConstants.sttInitializeTimeout);
          _initializeFuture = null;
          _logStep('initialize', _available ? 'ok' : 'false');
          if (_available) {
            _initialized = true;
          }
        } on TimeoutException {
          _logStep('initialize', 'timeout');
          // GIỮ _initializeFuture (đang chờ) — lượt sau dùng lại, không gọi
          // initialize thêm một lần song song.
          return SpeechRecognitionOutcome.unavailable(
            detail:
                'initialize hết thời gian sau ${PronunciationConstants.sttInitializeTimeout.inSeconds}s',
          );
        }
      }
      if (!_available) {
        _logStep('hasPermission', 'start');
        late bool hasPerm;
        try {
          hasPerm = await _engine.hasPermission
              .timeout(PronunciationConstants.sttQueryTimeout);
        } on TimeoutException {
          _logStep('hasPermission', 'timeout');
          return SpeechRecognitionOutcome.unavailable(
            detail:
                'hasPermission hết thời gian sau ${PronunciationConstants.sttQueryTimeout.inSeconds}s',
          );
        } catch (e) {
          return SpeechRecognitionOutcome.failure(
            'Kiểm tra quyền micro thất bại: $e',
          );
        }
        _logStep('hasPermission', hasPerm ? 'true' : 'false');
        return hasPerm
            ? const SpeechRecognitionOutcome.unavailable(
                detail: 'initialize trả false nhưng đã cấp quyền micro',
              )
            : const SpeechRecognitionOutcome.permissionDenied();
      }
    } catch (e) {
      _initializeFuture = null;
      return SpeechRecognitionOutcome.failure('Khởi tạo STT thất bại: $e');
    }

    // locales: hết giờ hoặc lỗi → BỎ QUA kiểm tra locale trước, vẫn nghe en_US
    // (engine không hỗ trợ sẽ trả error_language_not_supported/unavailable →
    // đã ánh xạ LocaleUnavailable).
    _logStep('locales', 'start');
    try {
      final locales = await _engine.locales()
          .timeout(PronunciationConstants.sttQueryTimeout);
      _logStep('locales', 'ok(${locales.length})');
      final ids = [for (final locale in locales) locale.localeId];
      if (!containsLocale(ids, PronunciationConstants.speechLocaleId)) {
        return const SpeechRecognitionOutcome.localeUnavailable();
      }
    } on TimeoutException {
      _logStep('locales', 'timeout — bỏ qua kiểm tra locale, vẫn nghe en_US');
    } catch (e) {
      _logStep('locales', 'error — bỏ qua kiểm tra locale, vẫn nghe en_US ($e)');
    }

    return null;
  }

  void _handleResult(int sessionId, SpeechRecognitionResult result) {
    if (sessionId != _sessionId) return;
    if (kDebugMode) {
      debugPrint(
        'SpeechToText.onResult: final=${result.finalResult} '
        'chars=${result.recognizedWords.length} '
        '@ ${DateTime.now().toIso8601String()}',
      );
    }
    _logNoResponseCanceledByEventIfActive();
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
    if (_pending == null) return;
    if (kDebugMode) {
      debugPrint(
        'SpeechToText.onError: code="${error.errorMsg}" '
        '@ ${DateTime.now().toIso8601String()}',
      );
    }
    _logNoResponseCanceledByEventIfActive();
    _complete(_activeSessionId, mapSpeechErrorToOutcome(error.errorMsg));
  }

  void _onStatus(String status) {
    if (_pending == null) return;
    if (kDebugMode) {
      debugPrint(
        'SpeechToText.onStatus: "$status" @ ${DateTime.now().toIso8601String()}',
      );
    }
    _logNoResponseCanceledByEventIfActive();
    // 'done' mà vẫn chưa có kết quả → không nghe thấy lời nói.
    if (status == 'done') {
      _complete(_activeSessionId, const SpeechRecognitionOutcome.noSpeech());
    }
  }

  Future<void> _startListening(
    int sessionId,
    Completer<SpeechRecognitionOutcome> completer,
  ) async {
    // Timer phòng vệ tổng: tính từ lúc BẮT ĐẦU gọi listen.
    _defensiveTimer = Timer(
      PronunciationConstants.maxListeningDuration +
          PronunciationConstants.sttDefensiveTimeoutBuffer,
      () {
        if (!_isActive(sessionId, completer)) return;
        _complete(
          sessionId,
          const SpeechRecognitionOutcome.failure(
            'Hết thời gian chờ kết quả nhận dạng giọng nói.',
          ),
        );
      },
    );

    _logStep('listen', 'start');
    try {
      await _engine.listen(
        onResult: (result) => _handleResult(sessionId, result),
        listenOptions: SpeechListenOptions(
          partialResults: false,
          cancelOnError: true,
          listenMode: ListenMode.confirmation,
          pauseFor: PronunciationConstants.maxSilenceDuration,
          listenFor: PronunciationConstants.maxListeningDuration,
          localeId: PronunciationConstants.speechLocaleId,
        ),
      ).timeout(PronunciationConstants.sttStartTimeout);
      _logStep('listen', 'ok');
    } on TimeoutException {
      _logStep('listen', 'timeout');
      await _cancelPluginQuietly();
      _complete(
        sessionId,
        SpeechRecognitionOutcome.unavailable(
          detail:
              'listen không trả về sau ${PronunciationConstants.sttStartTimeout.inSeconds}s',
        ),
      );
      return;
    } catch (e) {
      _complete(sessionId, _mapListenException(e));
      return;
    }

    if (!_isActive(sessionId, completer)) return;

    // Sau khi listen trả về: chờ sự kiện đầu tiên (onStatus/onResult/onError).
    _noResponseTimer = Timer(PronunciationConstants.sttNoResponseTimeout, () {
      if (!_isActive(sessionId, completer)) return;
      unawaited(_cancelPluginQuietly());
      _complete(
        sessionId,
        const SpeechRecognitionOutcome.unavailable(
          detail: 'không có sự kiện nào từ plugin sau khi listen bắt đầu',
        ),
      );
    });
  }

  void _complete(int sessionId, SpeechRecognitionOutcome outcome) {
    if (_pending == null || sessionId != _sessionId) return;
    final completer = _pending;
    _pending = null;
    _activeSessionId = 0;
    _defensiveTimer?.cancel();
    _defensiveTimer = null;
    _noResponseTimer?.cancel();
    _noResponseTimer = null;
    // Completer chỉ được hoàn tất MỘT lần.
    if (!completer!.isCompleted) completer.complete(outcome);
  }

  bool _isActive(
    int sessionId,
    Completer<SpeechRecognitionOutcome> completer,
  ) =>
      identical(_pending, completer) && !completer.isCompleted;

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

  /// Gọi plugin cancel nhưng không chờ quá [PronunciationConstants.sttCancelTimeout]
  /// và nuốt mọi lỗi — để không giữ lượt/native treo.
  Future<void> _cancelPluginQuietly() async {
    _defensiveTimer?.cancel();
    _defensiveTimer = null;
    _noResponseTimer?.cancel();
    _noResponseTimer = null;
    _logStep('cancel', 'start');
    try {
      await _engine.cancel().timeout(PronunciationConstants.sttCancelTimeout);
      _logStep('cancel', 'ok');
    } on TimeoutException {
      _logStep('cancel', 'timeout (nuốt lỗi)');
    } catch (e) {
      _logStep('cancel', 'error (nuốt lỗi): $e');
    }
  }

  void _logStep(String step, String event) {
    if (!kDebugMode) return;
    debugPrint(
      'SpeechToText.step: $step $event @ ${DateTime.now().toIso8601String()}',
    );
  }

  /// Hủy timer "không phản hồi" khi nhận được BẤT KỲ sự kiện nào của lượt.
  void _logNoResponseCanceledByEventIfActive() {
    final timer = _noResponseTimer;
    if (timer == null || !timer.isActive) return;
    timer.cancel();
    _noResponseTimer = null;
    _logStep('noResponse', 'canceledByEvent');
  }

  @override
  Future<void> cancel() async {
    // Hoàn tất lượt đang chờ NGAY (không phụ thuộc plugin) — hủy luôn có
    // hiệu lực ngay dù plugin treo.
    final sessionId = _activeSessionId;
    final completer = _pending;
    if (completer != null && !completer.isCompleted) {
      _complete(sessionId, const SpeechRecognitionOutcome.noSpeech());
    }
    await _cancelPluginQuietly();
  }

  @override
  Future<void> dispose() async {
    _defensiveTimer?.cancel();
    _defensiveTimer = null;
    _noResponseTimer?.cancel();
    _noResponseTimer = null;
    final sessionId = _activeSessionId;
    final completer = _pending;
    if (completer != null && !completer.isCompleted) {
      _complete(
        sessionId,
        const SpeechRecognitionOutcome.failure('Dịch vụ nhận dạng đã bị hủy.'),
      );
    }
    await _cancelPluginQuietly();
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


