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
  SpeechToTextService({SttEngine? engine, DateTime Function()? now})
      : _engine = engine ?? SpeechToTextEngine(),
        _now = now ?? DateTime.now;

  final SttEngine _engine;

  /// Đồng hồ inject (mặc định DateTime.now) — MỌI mốc thời gian của service
  /// dùng đồng hồ này để test tiến đồng hồ giả cùng lúc với tester.pump (P9-3d).
  final DateTime Function() _now;

  bool _initialized = false;
  bool _available = false;

  /// Future của lời gọi `initialize` đang chờ (nếu có). Dùng lại để KHÔNG gọi
  /// `initialize` nhiều lần song song khi nó chưa trả về; kết quả đến muộn của
  /// lần đã hết giờ không được ghi đè trạng thái của lượt mới.
  Future<bool>? _initializeFuture;

  /// Completer của lượt nghe đang chờ (null khi không có lượt nào).
  Completer<SpeechRecognitionOutcome>? _pending;

  /// Id phiên hiện tại. Mọi callback của plugin (onResult/onError/onStatus) đều
  /// được lọc theo sessionId của lượt đang chờ.
  int _sessionId = 0;
  int _activeSessionId = 0;

  Timer? _defensiveTimer;
  Timer? _noResponseTimer;
  Timer? _graceTimer;
  Timer? _quickStopTimer;
  Timer? _partialSettleTimer;

  // ── B (locales cache) ──
  /// Đã giải quyết locales chưa (cache 1 lần/service).
  bool _localesResolved = false;
  /// true nếu locales hết giờ/lỗi → luôn bỏ qua kiểm tra locale.
  bool _localesSkipCheck = false;
  /// Có en_US trong danh sách locales (chỉ có nghĩa khi resolved && !skipCheck).
  bool _localesHaveEnUs = false;

  // ── D (xử lý sự kiện theo lượt) ──
  /// Đã nhận onStatus('listening') của CHÍNH lượt hiện tại chưa.
  bool _ownListeningSeen = false;
  /// Thời điểm nhận 'listening' của lượt hiện tại (_now()).
  DateTime? _listenStartedAt;
  /// Đã có kết quả (partial/final) của lượt hiện tại chưa.
  bool _receivedAnyResult = false;
  /// Đang ở trạng thái "dừng giả" (quick stop) — chờ kết quả/sttNoResponseTimeout.
  bool _quickStopActive = false;
  /// Lượt hiện tại đã kết thúc BÌNH THƯỜNG (nhận notListening/done ngoài dừng
  /// giả) chưa — cờ cho _startPartialSettle (hoàn tất sớm bằng kết quả tạm).
  bool _turnEnded = false;
  /// Kết quả tạm (partial) cuối cùng của lượt hiện tại.
  String? _lastPartialWords;
  double _lastPartialConfidence = 0;
  bool _lastPartialHasConfidenceRating = false;
  /// Thời điểm lượt TRƯỚC kết thúc (để so với sttFlushWindow khi xả D4).
  DateTime? _lastTurnEndedAt;

  @override
  Future<SpeechRecognitionOutcome> listenOnce() {
    if (_pending != null) {
      return Future.value(const SpeechRecognitionOutcome.failure(
        'Đang nghe — lượt trước chưa kết thúc.',
      ));
    }

    // Tạo lượt NGAY đầu hàm (trước _ensureReady) để cancel()/dispose() luôn
    // hoàn tất được lượt ở MỌI thời điểm (kể cả khi kẹt ở initialize).
    final sessionId = ++_sessionId;
    _activeSessionId = sessionId;
    final completer = Completer<SpeechRecognitionOutcome>();
    _pending = completer;

    // KHÔNG await việc chuẩn bị — trả về ngay để cancel()/dispose() hiệu lực
    // tức thì; mọi exception đi qua _complete.
    unawaited(_runTurn(sessionId, completer));
    return completer.future;
  }

  Future<void> _runTurn(
    int sessionId,
    Completer<SpeechRecognitionOutcome> completer,
  ) async {
    try {
      await _flushBeforeListen(sessionId, completer);
      if (!_isActive(sessionId, completer)) return;

      final readiness = await _ensureReady();
      if (readiness != null) {
        _complete(sessionId, readiness);
        return;
      }
      if (!_isActive(sessionId, completer)) return;

      await _startListening(sessionId, completer);
    } catch (e) {
      _complete(sessionId, _mapListenException(e));
    }
  }

  /// D4: Trước khi gọi listen cho lượt mới, nếu lượt trước kết thúc cách chưa
  /// quá [PronunciationConstants.sttFlushWindow] thì gọi engine.cancel() để xả
  /// kết quả/sự kiện còn treo của lượt cũ, rồi chờ
  /// [PronunciationConstants.sttFlushSettleDuration] để sự kiện hủy
  /// (notListening/doneNoResult) dội về trước 'listening' mới.
  Future<void> _flushBeforeListen(
    int sessionId,
    Completer<SpeechRecognitionOutcome> completer,
  ) async {
    final lastEndedAt = _lastTurnEndedAt;
    if (lastEndedAt == null) return;
    if (_now().difference(lastEndedAt) > PronunciationConstants.sttFlushWindow) {
      return;
    }

    _logDetail('flush cancel');
    try {
      await _engine.cancel().timeout(PronunciationConstants.sttCancelTimeout);
      _logDetail('flush cancel ok');
    } on TimeoutException {
      _logDetail('flush cancel timeout (nuốt lỗi)');
    } catch (e) {
      _logDetail('flush cancel error (nuốt lỗi): $e');
    }

    _logDetail('flush settle');
    // Chờ sự kiện hủy dội về trước 'listening' mới.
    final settleUntil =
        _now().add(PronunciationConstants.sttFlushSettleDuration);
    while (_now().isBefore(settleUntil)) {
      final remaining = settleUntil.difference(_now());
      await Future<void>.delayed(remaining);
      if (!_isActive(sessionId, completer)) return;
    }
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

    // locales (B): cache kết quả trong service — gọi tối đa MỘT lần mỗi service.
    // - Thành công thiếu en_US → luôn LocaleUnavailable.
    // - Hết giờ (sttLocalesTimeout) hoặc lỗi → luôn BỎ QUA kiểm tra locale,
    //   vẫn nghe en_US.
    if (!_localesResolved) {
      _logStep('locales', 'start');
      try {
        final locales = await _engine.locales()
            .timeout(PronunciationConstants.sttLocalesTimeout);
        _logStep('locales', 'ok(${locales.length})');
        _localesResolved = true;
        _localesSkipCheck = false;
        final ids = [for (final locale in locales) locale.localeId];
        _localesHaveEnUs =
            containsLocale(ids, PronunciationConstants.speechLocaleId);
        if (!_localesHaveEnUs) {
          return const SpeechRecognitionOutcome.localeUnavailable();
        }
      } on TimeoutException {
        _logStep('locales', 'timeout — bỏ qua kiểm tra locale, vẫn nghe en_US');
        _localesResolved = true;
        _localesSkipCheck = true;
      } catch (e) {
        _logStep(
          'locales',
          'error — bỏ qua kiểm tra locale, vẫn nghe en_US ($e)',
        );
        _localesResolved = true;
        _localesSkipCheck = true;
      }
    } else if (!_localesSkipCheck && !_localesHaveEnUs) {
      return const SpeechRecognitionOutcome.localeUnavailable();
    }

    return null;
  }

  void _handleResult(int sessionId, SpeechRecognitionResult result) {
    final completer = _pending;
    if (completer == null || !_isActive(sessionId, completer)) return;

    // D1: Chưa nhận 'listening' của CHÍNH lượt này → bỏ qua mọi onResult.
    if (!_ownListeningSeen) {
      _logDetail('ignored: before own listening (onResult)');
      return;
    }
    if (kDebugMode) {
      debugPrint(
        'SpeechToText.onResult: final=${result.finalResult} '
        'chars=${result.recognizedWords.length} '
        'confidence=${result.hasConfidenceRating ? result.confidence : 'N/A'} '
        'hasConfidenceRating=${result.hasConfidenceRating} '
        '@ ${_now().toIso8601String()}',
      );
    }

    final words = result.recognizedWords;
    if (words.trim().isEmpty) {
      // D2: Chuỗi rỗng/blank → bỏ qua (final rỗng = NoSpeech).
      if (result.finalResult) {
        _complete(sessionId, const SpeechRecognitionOutcome.noSpeech());
      }
      return;
    }

    if (result.finalResult) {
      // D2: final không rỗng → hoàn tất Success NGAY.
      _logDetail(
        'result used=final '
        'confidence=${result.hasConfidenceRating ? result.confidence : 'N/A'} '
        'hasConfidenceRating=${result.hasConfidenceRating}',
      );
      _complete(
        sessionId,
        mapSpeechResultToOutcome(
          words,
          result.confidence,
          result.hasConfidenceRating,
        ),
      );
      return;
    }

    // Non-final không rỗng → lưu _lastPartial (dự phòng khi hết giờ grace).
    _receivedAnyResult = true;
    _lastPartialWords = words;
    _lastPartialConfidence = result.confidence;
    _lastPartialHasConfidenceRating = result.hasConfidenceRating;
    if (_quickStopActive) {
      // Dừng giả nhưng đã có kết quả tạm → chuyển sang chờ grace bình thường
      // (KHÔNG hoàn tất sớm bằng partial — lượt vẫn chờ kết quả cuối).
      _quickStopActive = false;
      _quickStopTimer?.cancel();
      _quickStopTimer = null;
      _startGrace(sessionId, completer);
    } else if (_turnEnded) {
      // Lượt đã kết thúc bình thường → hoàn tất sớm bằng kết quả tạm sau
      // sttPartialSettleDuration (mỗi kết quả tạm mới đặt lại đồng hồ).
      _startPartialSettle(sessionId, completer);
    }
  }

  void _onError(SpeechRecognitionError error) {
    if (_pending == null) return;
    if (kDebugMode) {
      debugPrint(
        'SpeechToText.onError: code="${error.errorMsg}" '
        '@ ${_now().toIso8601String()}',
      );
    }
    _complete(_activeSessionId, mapSpeechErrorToOutcome(error.errorMsg));
  }

  void _onStatus(String status) {
    if (_pending == null) return;
    if (kDebugMode) {
      debugPrint(
        'SpeechToText.onStatus: "$status" @ ${_now().toIso8601String()}',
      );
    }

    switch (status) {
      case 'listening':
        // D1: Đánh dấu đã nhận 'listening' của CHÍNH lượt này.
        if (_ownListeningSeen) return;
        _ownListeningSeen = true;
        _listenStartedAt = _now();
        _noResponseTimer?.cancel();
        _noResponseTimer = null;
        return;
      case 'notListening':
      case 'done':
        _onTurnEnd(status);
        return;
      default:
        return;
    }
  }

  /// D3: Xử lý 'notListening'/'done' khi CHƯA có final.
  void _onTurnEnd(String status) {
    final sessionId = _activeSessionId;
    final completer = _pending;
    if (completer == null || !_isActive(sessionId, completer)) return;

    // D1: Chưa nhận 'listening' của CHÍNH lượt này → bỏ qua.
    if (!_ownListeningSeen) {
      _logDetail('ignored: before own listening (onStatus "$status")');
      return;
    }
    if (_graceTimer?.isActive ?? false) return;
    if (_quickStopActive) return;
    // notListening rồi done liên tiếp: đồng hồ partial đã bật thì không đặt lại.
    if (_partialSettleTimer?.isActive ?? false) return;

    final elapsedSinceListen = _listenStartedAt == null
        ? Duration.zero
        : _now().difference(_listenStartedAt!);

    // D3a: 'notListening'/'done' trong sttMinListenDuration sau 'listening'
    // và chưa có kết quả nào → dừng giả: KHÔNG hoàn tất; đặt lại timer không
    // phản hồi (sttNoResponseTimeout); hết giờ vẫn không kết quả → Unavailable.
    if (!_receivedAnyResult &&
        elapsedSinceListen <= PronunciationConstants.sttMinListenDuration) {
      _quickStopActive = true;
      _logDetail('ignored: quick stop ${elapsedSinceListen.inMilliseconds}ms');
      _quickStopTimer = Timer(PronunciationConstants.sttNoResponseTimeout, () {
        if (!_isActive(sessionId, completer)) return;
        if (_receivedAnyResult) return;
        unawaited(_cancelPluginQuietly());
        _complete(
          sessionId,
          const SpeechRecognitionOutcome.unavailable(
            detail: 'dịch vụ nhận dạng dừng ngay sau khi bắt đầu nghe, không có kết quả',
          ),
        );
      });
      return;
    }

    // D3b: Kết thúc bình thường → đánh dấu lượt đã kết thúc. Nếu đã có kết quả
    // tạm → hoàn tất sớm sau sttPartialSettleDuration; ngược lại chờ grace
    // (sttResultGraceDuration) như cũ.
    _turnEnded = true;
    final partial = _lastPartialWords;
    if (partial != null && partial.trim().isNotEmpty) {
      _startPartialSettle(sessionId, completer);
      return;
    }
    _startGrace(sessionId, completer);
  }

  void _startGrace(
    int sessionId,
    Completer<SpeechRecognitionOutcome> completer,
  ) {
    if (_graceTimer?.isActive ?? false) return;
    _logDetail('grace start');
    _graceTimer = Timer(PronunciationConstants.sttResultGraceDuration, () {
      if (!_isActive(sessionId, completer)) return;
      final partial = _lastPartialWords;
      if (partial != null && partial.trim().isNotEmpty) {
        _logDetail(
          'result used=partial '
          'confidence=${_lastPartialHasConfidenceRating ? _lastPartialConfidence : 'N/A'} '
          'hasConfidenceRating=$_lastPartialHasConfidenceRating',
        );
        _complete(
          sessionId,
          SpeechRecognitionOutcome.success(
            recognizedWords: partial,
            confidence: _lastPartialHasConfidenceRating
                ? _lastPartialConfidence
                : null,
            hasConfidenceRating: _lastPartialHasConfidenceRating,
          ),
        );
      } else {
        _complete(sessionId, const SpeechRecognitionOutcome.noSpeech());
      }
    });
  }

  /// Hoàn tất sớm lượt đã kết thúc bằng kết quả tạm cuối
  /// ([PronunciationConstants.sttPartialSettleDuration]) — tránh chờ final của
  /// plugin (~ +2s sau done). Mỗi kết quả tạm mới không rỗng gọi lại hàm này để
  /// đặt lại đồng hồ.
  void _startPartialSettle(
    int sessionId,
    Completer<SpeechRecognitionOutcome> completer,
  ) {
    _partialSettleTimer?.cancel();
    _partialSettleTimer =
        Timer(PronunciationConstants.sttPartialSettleDuration, () {
      if (!_isActive(sessionId, completer)) return;
      final partial = _lastPartialWords;
      if (partial != null && partial.trim().isNotEmpty) {
        _logDetail(
          'result used=partial-early '
          'confidence=${_lastPartialHasConfidenceRating ? _lastPartialConfidence : 'N/A'} '
          'hasConfidenceRating=$_lastPartialHasConfidenceRating',
        );
        _complete(
          sessionId,
          SpeechRecognitionOutcome.success(
            recognizedWords: partial,
            confidence: _lastPartialHasConfidenceRating
                ? _lastPartialConfidence
                : null,
            hasConfidenceRating: _lastPartialHasConfidenceRating,
          ),
        );
      } else {
        _complete(sessionId, const SpeechRecognitionOutcome.noSpeech());
      }
    });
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
          partialResults: true,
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

    // Sau khi listen trả về: chờ sự kiện đầu tiên của CHÍNH lượt này
    // (onStatus('listening')/onResult/onError). Nếu không có gì → Unavailable.
    _noResponseTimer = Timer(PronunciationConstants.sttNoResponseTimeout, () {
      if (!_isActive(sessionId, completer)) return;
      if (_ownListeningSeen) return;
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
    _graceTimer?.cancel();
    _graceTimer = null;
    _quickStopTimer?.cancel();
    _quickStopTimer = null;
    _partialSettleTimer?.cancel();
    _partialSettleTimer = null;
    _ownListeningSeen = false;
    _listenStartedAt = null;
    _receivedAnyResult = false;
    _quickStopActive = false;
    _turnEnded = false;
    _lastPartialWords = null;
    _lastPartialHasConfidenceRating = false;
    // D4: ghi nhận thời điểm lượt này kết thúc (để so với sttFlushWindow).
    _lastTurnEndedAt = _now();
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
      if (kDebugMode) debugPrint('SpeechToText listen error: $error');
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
    _graceTimer?.cancel();
    _graceTimer = null;
    _quickStopTimer?.cancel();
    _quickStopTimer = null;
    _partialSettleTimer?.cancel();
    _partialSettleTimer = null;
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
      'SpeechToText.step: $step $event @ ${_now().toIso8601String()}',
    );
  }

  void _logDetail(String message) {
    if (!kDebugMode) return;
    debugPrint('SpeechToText: $message @ ${_now().toIso8601String()}');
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
    _graceTimer?.cancel();
    _graceTimer = null;
    _quickStopTimer?.cancel();
    _quickStopTimer = null;
    _partialSettleTimer?.cancel();
    _partialSettleTimer = null;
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


