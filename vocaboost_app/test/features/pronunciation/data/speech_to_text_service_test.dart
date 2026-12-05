import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart' as stt;
import 'package:speech_to_text/speech_to_text.dart';
import 'package:vocaboost_app/features/pronunciation/data/speech_to_text_service.dart';
import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_result.dart';

/// Engine STT giả để test [SpeechToTextService] (P9-3c) — KHÔNG chạm plugin.
class FakeSttEngine implements SttEngine {
  FakeSttEngine({
    this.initializeResult = true,
    this.permissionResult = true,
    List<LocaleName>? localesResult,
    this.initializeGate,
    this.permissionGate,
    this.localesGate,
    this.listenGate,
    this.cancelGate,
  }) : localesResult = localesResult ?? [LocaleName('en_US', 'English (US)')];

  bool initializeResult;
  bool permissionResult;
  List<LocaleName> localesResult;

  Completer<bool>? initializeGate;
  Completer<bool>? permissionGate;
  Completer<List<LocaleName>>? localesGate;
  Completer<void>? listenGate;
  Completer<void>? cancelGate;

  int initializeCalls = 0;
  int permissionCalls = 0;
  int localesCalls = 0;
  int listenCalls = 0;
  int cancelCalls = 0;

  void Function(SpeechRecognitionError error)? onErrorHandler;
  void Function(String status)? onStatusHandler;
  void Function(stt.SpeechRecognitionResult result)? onResultHandler;
  SpeechListenOptions? lastListenOptions;

  @override
  Future<bool> initialize({
    required void Function(SpeechRecognitionError error) onError,
    required void Function(String status) onStatus,
  }) {
    initializeCalls++;
    onErrorHandler = onError;
    onStatusHandler = onStatus;
    final gate = initializeGate;
    if (gate != null) return gate.future;
    return Future.value(initializeResult);
  }

  @override
  Future<bool> get hasPermission {
    permissionCalls++;
    final gate = permissionGate;
    if (gate != null) return gate.future;
    return Future.value(permissionResult);
  }

  @override
  Future<List<LocaleName>> locales() {
    localesCalls++;
    final gate = localesGate;
    if (gate != null) return gate.future;
    return Future.value(localesResult);
  }

  @override
  Future<void> listen({
    required void Function(stt.SpeechRecognitionResult result) onResult,
    required SpeechListenOptions listenOptions,
  }) {
    listenCalls++;
    onResultHandler = onResult;
    lastListenOptions = listenOptions;
    final gate = listenGate;
    if (gate != null) return gate.future;
    return Future.value();
  }

  @override
  Future<void> cancel() {
    cancelCalls++;
    final gate = cancelGate;
    if (gate != null) return gate.future;
    return Future.value();
  }
}

void main() {
  group('mapSpeechResultToOutcome', () {
    test('có chữ + confidence cao → Success giữ nguyên words/confidence/rating',
        () {
      final outcome = mapSpeechResultToOutcome('hello world', 0.93, true);
      expect(outcome, isA<SpeechRecognitionSuccess>());
      final success = outcome as SpeechRecognitionSuccess;
      expect(success.recognizedWords, 'hello world');
      expect(success.confidence, 0.93);
      expect(success.hasConfidenceRating, isTrue);
    });

    test('có chữ + confidence thấp → Success (confidence vẫn giữ)', () {
      final success = mapSpeechResultToOutcome('banana', 0.31, true)
          as SpeechRecognitionSuccess;
      expect(success.recognizedWords, 'banana');
      expect(success.confidence, 0.31);
      expect(success.hasConfidenceRating, isTrue);
    });

    test('không có rating (plugin trả -1) → Success(confidence = null)', () {
      final success = mapSpeechResultToOutcome('apple', -1, false)
          as SpeechRecognitionSuccess;
      expect(success.hasConfidenceRating, isFalse);
      expect(success.confidence, isNull);
      expect(success.recognizedWords, 'apple');
    });

    test('chuỗi rỗng → NoSpeech', () {
      expect(
        mapSpeechResultToOutcome('', 0, false),
        isA<NoSpeechOutcome>(),
      );
    });

    test('toàn khoảng trắng → NoSpeech', () {
      expect(
        mapSpeechResultToOutcome('   ', 0, false),
        isA<NoSpeechOutcome>(),
      );
    });
  });

  group('mapSpeechErrorToOutcome', () {
    test('error_permission → PermissionDenied', () {
      expect(
        mapSpeechErrorToOutcome('error_permission'),
        isA<PermissionDeniedOutcome>(),
      );
    });

    test('error_no_match → NoSpeech', () {
      expect(
        mapSpeechErrorToOutcome('error_no_match'),
        isA<NoSpeechOutcome>(),
      );
    });

    test('error_speech_timeout → NoSpeech', () {
      expect(
        mapSpeechErrorToOutcome('error_speech_timeout'),
        isA<NoSpeechOutcome>(),
      );
    });

    test('error_language_not_supported → LocaleUnavailable', () {
      expect(
        mapSpeechErrorToOutcome('error_language_not_supported'),
        isA<LocaleUnavailableOutcome>(),
      );
    });

    test('error_language_unavailable → LocaleUnavailable', () {
      expect(
        mapSpeechErrorToOutcome('error_language_unavailable'),
        isA<LocaleUnavailableOutcome>(),
      );
    });

    test('error_speech_recognizer_disabled → Unavailable', () {
      expect(
        mapSpeechErrorToOutcome('error_speech_recognizer_disabled'),
        isA<UnavailableOutcome>(),
      );
    });

    test('các mã lỗi khác → Failure kèm mã lỗi trong message', () {
      const codes = [
        'error_audio_error',
        'error_client',
        'error_network',
        'error_network_timeout',
        'error_busy',
        'error_server',
        'error_server_disconnected',
        'error_too_many_requests',
        'error_retry',
        'error_unknown (1234)',
      ];
      for (final code in codes) {
        final outcome = mapSpeechErrorToOutcome(code);
        expect(outcome, isA<FailureOutcome>(), reason: '$code phải là Failure');
        expect((outcome as FailureOutcome).message, code);
      }
    });
  });

  group('containsLocale', () {
    test('en_US khớp en_US', () {
      expect(containsLocale(['en_US'], 'en_US'), isTrue);
    });

    test('en-US khớp en_US (dấu phân cách khác)', () {
      expect(containsLocale(['en-US'], 'en_US'), isTrue);
    });

    test('EN_us khớp en_US (hoa thường)', () {
      expect(containsLocale(['EN_us'], 'en_US'), isTrue);
    });

    test('chỉ có en_GB → false', () {
      expect(containsLocale(['en_GB'], 'en_US'), isFalse);
    });

    test('danh sách rỗng → false', () {
      expect(containsLocale([], 'en_US'), isFalse);
    });
  });
  group('SpeechToTextService — timeout/hủy (engine giả, đồng hồ giả)', () {
    testWidgets('initialize treo → Unavailable sau sttInitializeTimeout; không gọi listen', (tester) async {
      final engine = FakeSttEngine(initializeGate: Completer<bool>());
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));

      await tester.pump();
      expect(outcome, isNull);

      await tester.pump(const Duration(seconds: 21));
      expect(outcome, isA<UnavailableOutcome>());
      expect((outcome as UnavailableOutcome).detail, contains('initialize'));
      expect(engine.listenCalls, 0);
    });

    testWidgets('hasPermission treo → Unavailable sau sttQueryTimeout; không gọi listen', (tester) async {
      final engine = FakeSttEngine(
        initializeResult: false,
        permissionGate: Completer<bool>(),
      );
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));

      await tester.pump();
      expect(outcome, isNull);

      await tester.pump(const Duration(seconds: 6));
      expect(outcome, isA<UnavailableOutcome>());
      expect((outcome as UnavailableOutcome).detail, contains('hasPermission'));
      expect(engine.listenCalls, 0);
    });

    testWidgets('locales treo → bỏ qua kiểm tra locale, vẫn listen en_US; Success khi có kết quả', (tester) async {
      final engine = FakeSttEngine(localesGate: Completer<List<LocaleName>>());
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));

      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(engine.listenCalls, 1);
      expect(engine.lastListenOptions!.localeId, 'en_US');

      engine.onResultHandler!(
        stt.SpeechRecognitionResult.init(
          [stt.SpeechRecognitionWords('hello', null, 0.95)],
          stt.ResultType.finalResult,
        ),
      );
      await tester.pump(const Duration(seconds: 7));
      expect(outcome, isA<SpeechRecognitionSuccess>());
    });

    testWidgets('locales thiếu en_US → LocaleUnavailable; không gọi listen', (tester) async {
      final engine = FakeSttEngine(
        localesResult: [LocaleName('en_GB', 'English (UK)')],
      );
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));

      await tester.pump();
      expect(outcome, isA<LocaleUnavailableOutcome>());
      expect(engine.listenCalls, 0);
    });

    testWidgets('listen treo → Unavailable sau sttStartTimeout; plugin cancel được gọi', (tester) async {
      final engine = FakeSttEngine(listenGate: Completer<void>());
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));

      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(outcome, isA<UnavailableOutcome>());
      expect((outcome as UnavailableOutcome).detail, contains('listen'));
      expect(engine.cancelCalls, greaterThanOrEqualTo(1));
    });
  });

  group('SpeechToTextService — timeout/hủy (tiếp theo)', () {
    testWidgets('listen trả về nhưng không có sự kiện → Unavailable sau sttNoResponseTimeout; plugin cancel được gọi', (tester) async {
      final engine = FakeSttEngine();
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));

      await tester.pump();
      await tester.pump(const Duration(seconds: 7));
      expect(outcome, isA<UnavailableOutcome>());
      expect((outcome as UnavailableOutcome).detail, contains('sự kiện'));
      expect(engine.cancelCalls, greaterThanOrEqualTo(1));
    });

    testWidgets('có onStatus rồi onResult final → Success; timer không phản hồi bị hủy', (tester) async {
      final engine = FakeSttEngine();
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));

      await tester.pump();
      engine.onStatusHandler!('listening');
      engine.onResultHandler!(
        stt.SpeechRecognitionResult.init(
          [stt.SpeechRecognitionWords('hello', null, 0.95)],
          stt.ResultType.finalResult,
        ),
      );
      await tester.pump(const Duration(seconds: 7));
      expect(outcome, isA<SpeechRecognitionSuccess>());
    });

    testWidgets('cancel() khi kẹt ở initialize → NoSpeech ngay; listen không bao giờ được gọi dù initialize trả về sau', (tester) async {
      final engine = FakeSttEngine(initializeGate: Completer<bool>());
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));

      await tester.pump();
      unawaited(service.cancel());
      await tester.pump();

      // Lượt đã được hoàn tất bằng NoSpeech ngay lập tức; future ngoài chỉ
      // resolve sau khi _ensureReady() resume → cho initializeGate hoàn tất để
      // listenOnce resume (KHÔNG gọi listen vì lượt đã bị hủy).
      engine.initializeGate!.complete(true);
      await tester.pump();
      expect(outcome, isA<NoSpeechOutcome>());
      await tester.pump(const Duration(seconds: 1));
      expect(engine.listenCalls, 0);
    });

    testWidgets('cancel() khi plugin cancel treo → vẫn trả về trong ≤ sttCancelTimeout', (tester) async {
      final engine = FakeSttEngine(cancelGate: Completer<void>());
      final service = SpeechToTextService(engine: engine);
      var completed = false;
      unawaited(service.cancel().then((_) => completed = true));

      await tester.pump();
      expect(completed, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(completed, isTrue);
    });

    testWidgets('listenOnce lần hai khi đang chờ → Failure; lượt đầu vẫn hoàn tất bình thường', (tester) async {
      final engine = FakeSttEngine(initializeGate: Completer<bool>());
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? first;
      SpeechRecognitionOutcome? second;
      unawaited(service.listenOnce().then((o) => first = o));
      await tester.pump();
      unawaited(service.listenOnce().then((o) => second = o));
      await tester.pump();
      expect(second, isA<FailureOutcome>());
      expect(first, isNull);

      engine.initializeGate!.complete(true);
      await tester.pump();
      engine.onResultHandler!(
        stt.SpeechRecognitionResult.init(
          [stt.SpeechRecognitionWords('hello', null, 0.95)],
          stt.ResultType.finalResult,
        ),
      );
      await tester.pump(const Duration(seconds: 7));
      expect(first, isA<SpeechRecognitionSuccess>());
      expect(engine.listenCalls, 1);
    });

    testWidgets('dispose() hoàn tất lượt đang chờ bằng Failure', (tester) async {
      final engine = FakeSttEngine(initializeGate: Completer<bool>());
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));

      await tester.pump();
      unawaited(service.dispose());
      await tester.pump();

      engine.initializeGate!.complete(true);
      await tester.pump();
      expect(outcome, isA<FailureOutcome>());
      await tester.pump(const Duration(seconds: 1));
      expect(engine.listenCalls, 0);
    });
  });

  group('UnavailableOutcome.detail', () {
    test('cùng detail → == và hashCode bằng nhau (gồm null)', () {
      const a = UnavailableOutcome(detail: 'timeout');
      const b = UnavailableOutcome(detail: 'timeout');
      const c = UnavailableOutcome();
      const d = UnavailableOutcome();
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(c, equals(d));
      expect(c.hashCode, d.hashCode);
    });

    test('khác detail → không bằng nhau', () {
      const a = UnavailableOutcome(detail: 'timeout');
      const b = UnavailableOutcome(detail: 'other');
      const n = UnavailableOutcome();
      expect(a, isNot(equals(b)));
      expect(a, isNot(equals(n)));
    });
  });

}
