import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart' as stt;
import 'package:speech_to_text/speech_to_text.dart';
import 'package:vocaboost_app/core/constants/pronunciation_constants.dart';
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

/// Đồng hồ giả để test MỌI mốc thời gian của SpeechToTextService (P9-3d):
/// test tiến đồng hồ giả cùng lúc với tester.pump(Duration).
class _FakeClock {
  _FakeClock([DateTime? start])
      : _value = start ?? DateTime.utc(2026, 12, 4, 8, 0);

  DateTime _value;
  DateTime get now => _value;
  void advance(Duration d) => _value = _value.add(d);
}

SpeechToTextService _serviceWithClock(SttEngine engine, _FakeClock clock) =>
    SpeechToTextService(engine: engine, now: () => clock.now);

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
      engine.onStatusHandler!('listening');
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

  group('P9-3d — xử lý kết quả/sự kiện theo lượt (engine giả + đồng hồ giả)', () {
    stt.SpeechRecognitionResult finalResult(String words) =>
        stt.SpeechRecognitionResult.init(
          [stt.SpeechRecognitionWords(words, null, 0.9)],
          stt.ResultType.finalResult,
        );
    stt.SpeechRecognitionResult partialResult(String words) =>
        stt.SpeechRecognitionResult.init(
          [stt.SpeechRecognitionWords(words, null, 0.8)],
          stt.ResultType.partial,
        );

    testWidgets('(1) listening→notListening→done (2s) rồi final=false, final=true → Success', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening');
      engine.onStatusHandler!('done');
      expect(outcome, isNull);

      clock.advance(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      engine.onResultHandler!(partialResult('passport'));
      expect(outcome, isNull);

      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onResultHandler!(finalResult('passport'));
      await tester.pump();
      expect(outcome, isA<SpeechRecognitionSuccess>());
      expect((outcome as SpeechRecognitionSuccess).recognizedWords, 'passport');
    });

    testWidgets('(2) chỉ có partial rồi im lặng quá grace → Success bằng partial', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening');
      engine.onStatusHandler!('done');

      clock.advance(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      engine.onResultHandler!(partialResult('hungry'));

      clock.advance(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3)); // grace hết giờ
      expect(outcome, isA<SpeechRecognitionSuccess>());
      expect((outcome as SpeechRecognitionSuccess).recognizedWords, 'hungry');
    });

    testWidgets('(3) không kết quả → NoSpeech sau grace', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening');
      engine.onStatusHandler!('done');

      clock.advance(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 4));
      expect(outcome, isA<NoSpeechOutcome>());
    });

    testWidgets('(4) done đến TRƯỚC listening của chính lượt → bỏ qua, lượt tiếp tục', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('done'); // của lượt cũ → bỏ qua
      expect(outcome, isNull);

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(finalResult('hello'));
      await tester.pump();
      expect(outcome, isA<SpeechRecognitionSuccess>());
    });

    testWidgets('(5) onResult đến trước listening → bỏ qua', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onResultHandler!(finalResult('hello')); // trước listening → bỏ qua
      expect(outcome, isNull);

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(finalResult('hello'));
      await tester.pump();
      expect(outcome, isA<SpeechRecognitionSuccess>());
    });

    testWidgets('(6) listening rồi notListening 9ms + có kết quả thật sau → Success', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      clock.advance(const Duration(milliseconds: 9));
      await tester.pump(const Duration(milliseconds: 9));
      engine.onStatusHandler!('notListening'); // dừng giả
      expect(outcome, isNull);

      clock.advance(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      engine.onResultHandler!(finalResult('hungry'));
      await tester.pump();
      expect(outcome, isA<SpeechRecognitionSuccess>());
    });

    testWidgets('(7) listening rồi notListening 9ms + không gì nữa → Unavailable "dừng ngay" sau sttNoResponseTimeout', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      clock.advance(const Duration(milliseconds: 9));
      await tester.pump(const Duration(milliseconds: 9));
      engine.onStatusHandler!('notListening');
      engine.onStatusHandler!('done');
      expect(outcome, isNull);

      clock.advance(const Duration(seconds: 7));
      await tester.pump(const Duration(seconds: 7));
      expect(outcome, isA<UnavailableOutcome>());
      expect((outcome as UnavailableOutcome).detail, contains('dừng ngay'));
    });

    testWidgets('(8) lượt mới trong FlushWindow → cancel trước listen + chờ settle; ngoài cửa sổ → không', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);

      // Lượt 1 hoàn tất để đặt _lastTurnEndedAt.
      SpeechRecognitionOutcome? first;
      unawaited(service.listenOnce().then((o) => first = o));
      await tester.pump();
      engine.onStatusHandler!('listening');
      engine.onResultHandler!(finalResult('first'));
      await tester.pump();
      expect(first, isA<SpeechRecognitionSuccess>());

      // Lượt 2 ngay lập tức (trong cửa sổ 3s).
      final cancelBefore = engine.cancelCalls;
      final listenBefore = engine.listenCalls;
      SpeechRecognitionOutcome? second;
      unawaited(service.listenOnce().then((o) => second = o));
      await tester.pump();
      expect(engine.cancelCalls, cancelBefore + 1); // đã xả
      expect(engine.listenCalls, listenBefore); // chưa listen (đang chờ settle)

      clock.advance(const Duration(milliseconds: 199));
      await tester.pump(const Duration(milliseconds: 199));
      expect(engine.listenCalls, listenBefore); // vẫn chưa (dưới 200ms)

      clock.advance(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(engine.listenCalls, listenBefore + 1); // hết settle → listen

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(finalResult('second'));
      await tester.pump();
      expect(second, isA<SpeechRecognitionSuccess>());

      // Lượt 3 ngoài cửa sổ (> 3s).
      clock.advance(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 4));
      final cancelBefore2 = engine.cancelCalls;
      final listenBefore2 = engine.listenCalls;
      SpeechRecognitionOutcome? third;
      unawaited(service.listenOnce().then((o) => third = o));
      await tester.pump();
      expect(engine.cancelCalls, cancelBefore2); // không xả
      expect(engine.listenCalls, listenBefore2 + 1);
      engine.onStatusHandler!('listening');
      engine.onResultHandler!(finalResult('third'));
      await tester.pump();
      expect(third, isA<SpeechRecognitionSuccess>());
    });

    testWidgets('(9) cancel() khi _ensureReady còn treo → NoSpeech ngay (không tiến thời gian), không gọi listen', (tester) async {
      final engine = FakeSttEngine(initializeGate: Completer<bool>());
      final service = SpeechToTextService(engine: engine);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump(); // ensureReady bắt đầu, treo ở initialize
      expect(outcome, isNull);

      await service.cancel();
      await tester.pump();
      expect(outcome, isA<NoSpeechOutcome>());

      engine.initializeGate!.complete(true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(engine.listenCalls, 0);
    });

    testWidgets('(10) locales hết giờ 2 lượt liên tiếp → gọi đúng 1 lần, lượt 2 không chờ', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine(localesGate: Completer<List<LocaleName>>());
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? first;
      unawaited(service.listenOnce().then((o) => first = o));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2)); // sttLocalesTimeout
      expect(engine.localesCalls, 1);
      expect(engine.listenCalls, 1);
      engine.onStatusHandler!('listening');
      engine.onResultHandler!(finalResult('hello'));
      await tester.pump();
      expect(first, isA<SpeechRecognitionSuccess>());

      // Lượt 2 ngay lập tức → trong FlushWindow, cần xả + chờ settle 200ms.
      SpeechRecognitionOutcome? second;
      unawaited(service.listenOnce().then((o) => second = o));
      await tester.pump();
      clock.advance(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(engine.localesCalls, 1); // không gọi lại
      expect(engine.listenCalls, 2); // lượt 2 không chờ locales
      engine.onStatusHandler!('listening');
      engine.onResultHandler!(finalResult('world'));
      await tester.pump();
      expect(second, isA<SpeechRecognitionSuccess>());
    });

    testWidgets('(10b) locales thiếu en_US → 2 lượt đều LocaleUnavailable với 1 lần gọi', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine(
        localesResult: [LocaleName('en_GB', 'English (UK)')],
      );
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? first;
      unawaited(service.listenOnce().then((o) => first = o));
      await tester.pump();
      expect(first, isA<LocaleUnavailableOutcome>());
      expect(engine.localesCalls, 1);
      expect(engine.listenCalls, 0);

      // Lượt 2 ngay lập tức → trong FlushWindow, cần xả + chờ settle 200ms.
      SpeechRecognitionOutcome? second;
      unawaited(service.listenOnce().then((o) => second = o));
      await tester.pump();
      clock.advance(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(second, isA<LocaleUnavailableOutcome>());
      expect(engine.localesCalls, 1);
      expect(engine.listenCalls, 0);
    });

    testWidgets('(11) partialResults=true được truyền vào listen', (tester) async {
      final engine = FakeSttEngine();
      final service = SpeechToTextService(engine: engine);
      unawaited(service.listenOnce());
      await tester.pump();
      expect(engine.listenCalls, 1);
      expect(engine.lastListenOptions!.partialResults, isTrue);

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(finalResult('x'));
      await tester.pump();
    });
  });

  group('P9-3f — tinh chỉnh thời gian nghe + hoàn tất sớm bằng kết quả tạm', () {
    stt.SpeechRecognitionResult finalResult(String words) =>
        stt.SpeechRecognitionResult.init(
          [stt.SpeechRecognitionWords(words, null, 0.9)],
          stt.ResultType.finalResult,
        );
    stt.SpeechRecognitionResult partialResult(String words) =>
        stt.SpeechRecognitionResult.init(
          [stt.SpeechRecognitionWords(words, null, 0.8)],
          stt.ResultType.partial,
        );

    testWidgets('(f1) done→partial office sau 0,1s rồi im lặng → Success sau 500ms kể từ partial (không chờ 2s)', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening');
      engine.onStatusHandler!('done');
      expect(outcome, isNull);

      // partial đến sau done ~0,1s (đúng log máy ảo 2026-12-05).
      clock.advance(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      engine.onResultHandler!(partialResult('office'));
      expect(outcome, isNull);

      // Sau 500ms kể từ partial → Success bằng partial (không chờ 2s).
      clock.advance(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(outcome, isA<SpeechRecognitionSuccess>());
      final success = outcome as SpeechRecognitionSuccess;
      expect(success.recognizedWords, 'office');
      expect(success.confidence, 0.8); // giữ nguyên confidence của partial
      expect(success.hasConfidenceRating, isTrue);
    });

    testWidgets('(f2) partial đã có trước notListening → Success sau 500ms kể từ notListening', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(partialResult('hungry'));
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening');
      engine.onStatusHandler!('done');
      expect(outcome, isNull);

      clock.advance(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(outcome, isA<SpeechRecognitionSuccess>());
      expect((outcome as SpeechRecognitionSuccess).recognizedWords, 'hungry');
    });

    testWidgets('(f3) partial mới trong 500ms đặt lại bộ đếm → dùng partial mới nhất', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(partialResult('hi'));
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening'); // bật đồng hồ settle (500ms)
      engine.onStatusHandler!('done');
      expect(outcome, isNull);

      // partial mới ở 300ms (trong 500ms) → đặt lại đồng hồ.
      clock.advance(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      engine.onResultHandler!(partialResult('happy'));
      expect(outcome, isNull);

      // 300ms sau partial mới (tổng 600ms kể từ notListening) → vẫn chưa xong.
      clock.advance(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(outcome, isNull);

      // Hết 500ms kể từ partial mới → Success bằng 'happy'.
      clock.advance(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(outcome, isA<SpeechRecognitionSuccess>());
      expect((outcome as SpeechRecognitionSuccess).recognizedWords, 'happy');
    });

    testWidgets('(f4) final đến trước khi hết 500ms → dùng final, không dùng partial', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(partialResult('hello'));
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening');
      engine.onStatusHandler!('done');
      expect(outcome, isNull);

      clock.advance(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      engine.onResultHandler!(finalResult('hello'));
      await tester.pump();
      expect(outcome, isA<SpeechRecognitionSuccess>());
      expect((outcome as SpeechRecognitionSuccess).confidence, 0.9);

      // Không có kết quả muộn nào sau đó.
      clock.advance(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(outcome, isA<SpeechRecognitionSuccess>());
    });

    testWidgets('(f5) không có partial → hành vi cũ (grace; error_no_match → NoSpeech)', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening');
      engine.onStatusHandler!('done');
      expect(outcome, isNull);

      // Trong grace, error_no_match → NoSpeech ngay.
      clock.advance(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      engine.onErrorHandler!(SpeechRecognitionError('error_no_match', false));
      await tester.pump();
      expect(outcome, isA<NoSpeechOutcome>());
    });

    testWidgets('(f6) listen nhận pauseFor/listenFor bằng hằng số mới (4s/8s)', (tester) async {
      final engine = FakeSttEngine();
      final service = SpeechToTextService(engine: engine);
      unawaited(service.listenOnce());
      await tester.pump();
      expect(engine.listenCalls, 1);
      expect(
        engine.lastListenOptions!.pauseFor,
        PronunciationConstants.maxSilenceDuration,
      );
      expect(
        engine.lastListenOptions!.listenFor,
        PronunciationConstants.maxListeningDuration,
      );

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(finalResult('x'));
      await tester.pump();
    });

    testWidgets('(f7) cancel() trong lúc đồng hồ partial đang chạy → hủy đồng hồ, không có kết quả muộn', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(partialResult('banana'));
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening');
      engine.onStatusHandler!('done');
      expect(outcome, isNull);

      // cancel() lúc settle đang chạy → NoSpeech ngay.
      await service.cancel();
      await tester.pump();
      expect(outcome, isA<NoSpeechOutcome>());

      // Qua 500ms không có kết quả muộn nào.
      clock.advance(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(outcome, isA<NoSpeechOutcome>());
    });

    testWidgets('(f8) dừng giả rồi có partial → KHÔNG hoàn tất sớm; chờ kết quả cuối', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      clock.advance(const Duration(milliseconds: 9));
      await tester.pump(const Duration(milliseconds: 9));
      engine.onStatusHandler!('notListening'); // dừng giả
      engine.onStatusHandler!('done');
      expect(outcome, isNull);

      // partial đến sau dừng giả → KHÔNG bật đồng hồ 500ms.
      engine.onResultHandler!(partialResult('interim'));
      expect(outcome, isNull);
      clock.advance(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(outcome, isNull);

      // Vẫn chờ kết quả cuối (final → Success).
      engine.onResultHandler!(finalResult('interim'));
      await tester.pump();
      expect(outcome, isA<SpeechRecognitionSuccess>());
      expect((outcome as SpeechRecognitionSuccess).recognizedWords, 'interim');
    });

    testWidgets('(f9) notListening rồi done liên tiếp không đặt lại đồng hồ settle', (tester) async {
      final clock = _FakeClock();
      final engine = FakeSttEngine();
      final service = _serviceWithClock(engine, clock);
      SpeechRecognitionOutcome? outcome;
      unawaited(service.listenOnce().then((o) => outcome = o));
      await tester.pump();

      engine.onStatusHandler!('listening');
      engine.onResultHandler!(partialResult('book'));
      clock.advance(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      engine.onStatusHandler!('notListening'); // bật đồng hồ settle (500ms)
      clock.advance(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 10));
      engine.onStatusHandler!('done'); // KHÔNG được đặt lại
      expect(outcome, isNull);

      // 500ms kể từ notListening (chứ không phải từ done) → đã Success.
      clock.advance(const Duration(milliseconds: 490));
      await tester.pump(const Duration(milliseconds: 490));
      expect(outcome, isA<SpeechRecognitionSuccess>());
      expect((outcome as SpeechRecognitionSuccess).recognizedWords, 'book');
    });
  });
}
