import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/services/ml_kit_language_detection_service.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/pronunciation/data/speech_to_text_service.dart';
import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_result.dart';
import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_service.dart';
import 'package:vocaboost_app/features/pronunciation/presentation/providers/pronunciation_providers.dart';
import 'package:vocaboost_app/features/pronunciation/presentation/screens/pronunciation_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary_repository.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_pronunciation_services.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

/// Service ném exception chứa chuỗi giả lập để đi qua đường catch ('$e')
/// của controller (P14a-2).
class _ThrowingSpeechRecognitionService implements SpeechRecognitionService {
  @override
  Future<SpeechRecognitionOutcome> listenOnce() async =>
      throw Exception('EXCEPTION_GIA_LAP_456');

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}
}

final _t0 = DateTime.utc(2026, 12, 4, 8, 0);

Vocabulary _v(String id, String word) => Vocabulary(
      id: id,
      word: word,
      meaning: 'mẹ',
      ipa: '/ˈmʌðər/',
      exampleEn: '',
      exampleVi: '',
      topicId: 'family',
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: true,
    );

WordProgress _p(String wordId, {double score = 80}) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: _t0.subtract(const Duration(days: 1)),
      lastReviewDate: _t0.subtract(const Duration(days: 2)),
      totalReviews: 3,
      correctReviews: 2,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: score,
      isWeak: false,
    );

/// Repository treo vĩnh viễn để test trạng thái loading.
class _HangingVocabularyRepository implements VocabularyRepository {
  @override
  Future<List<Vocabulary>> fetchActiveByTopic(String topicId) =>
      Completer<List<Vocabulary>>().future;

  @override
  Future<Vocabulary?> fetchVocabularyById(String id) =>
      Completer<Vocabulary?>().future;

  @override
  Future<List<Vocabulary>> fetchAllActive() =>
      Completer<List<Vocabulary>>().future;

  @override
  Future<void> prefetchActiveVocabularies() async {}
}

class _MarkerScaffold extends StatelessWidget {
  const _MarkerScaffold(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: Text(text)));
}

GoRouter _pronunciationRouter() => GoRouter(
      initialLocation: '/pronunciation',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const _MarkerScaffold('HOME')),
        GoRoute(path: '/topics', builder: (_, _) => const _MarkerScaffold('TOPICS')),
        GoRoute(path: '/pronunciation', builder: (_, _) => const PronunciationScreen()),
        GoRoute(
          path: '/pronunciation/word/:wordId',
          builder: (context, state) => PronunciationScreen(
            wordId: state.pathParameters['wordId']!,
          ),
        ),
      ],
    );

Future<ProviderContainer> pumpPronunciation(
  WidgetTester tester, {
  List<Vocabulary> vocabs = const [],
  Map<String, WordProgress> progress = const {},
  FakeProgressRepository? progressRepo,
  SpeechRecognitionService? speech,
  FakeMlKitLanguageDetectionService? mlKit,
  RecordingTtsService? tts,
  GoRouter? router,
  FakeStudySessionSink? sink,
}) async {
  final events = <String>[];
  final sp = speech ?? GatedSpeechRecognitionService(events);
  final tt = tts ?? RecordingTtsService(events);
  final mk = mlKit ?? FakeMlKitLanguageDetectionService();
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith((ref) => Stream.value('u1')),
      vocabularyRepositoryProvider.overrideWithValue(
        FakeVocabularyRepository(vocabularies: vocabs),
      ),
      topicRepositoryProvider.overrideWithValue(
        FakeTopicRepository(topics: topicsForVocabs(vocabs)),
      ),
      progressRepositoryProvider.overrideWithValue(
        progressRepo ?? FakeProgressRepository(progressByWord: progress),
      ),
      nowProvider.overrideWithValue(() => _t0),
      quizRandomProvider.overrideWithValue(math.Random(42)),
      ttsServiceProvider.overrideWithValue(tt),
      speechRecognitionServiceProvider.overrideWithValue(sp),
      mlKitLanguageDetectionServiceProvider.overrideWithValue(mk),
      studySessionSinkProvider.overrideWithValue(sink ?? FakeStudySessionSink()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router ?? _pronunciationRouter()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 60));
  return container;
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 20));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('Quá thời gian chờ $finder');
}

void main() {
  group('trạng thái khởi tạo', () {
    testWidgets('loading: tiến trình quay khi repository treo', (tester) async {
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value('u1')),
          vocabularyRepositoryProvider.overrideWithValue(
            _HangingVocabularyRepository(),
          ),
          topicRepositoryProvider.overrideWithValue(
            FakeTopicRepository(topics: const []),
          ),
          progressRepositoryProvider.overrideWithValue(FakeProgressRepository()),
          nowProvider.overrideWithValue(() => _t0),
          quizRandomProvider.overrideWithValue(math.Random(42)),
          ttsServiceProvider.overrideWithValue(RecordingTtsService(<String>[])),
          speechRecognitionServiceProvider.overrideWithValue(
            GatedSpeechRecognitionService(<String>[]),
          ),
          mlKitLanguageDetectionServiceProvider.overrideWithValue(
            FakeMlKitLanguageDetectionService(),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: _pronunciationRouter()),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('pronunciation-loading')), findsOneWidget);
    });

    testWidgets('empty: chưa có từ đã học', (tester) async {
      final router = _pronunciationRouter();
      await pumpPronunciation(
        tester,
        router: router,
        vocabs: [_v('w1', 'mother')],
        progress: const {},
      );

      expect(find.byKey(const Key('pronunciation-empty')), findsOneWidget);
      expect(find.textContaining('Bạn chưa có từ đã học'), findsOneWidget);
      await tester.tap(find.byKey(const Key('pronunciationLearnNew')));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');
    });

    testWidgets('error + nút Thử lại', (tester) async {
      final router = _pronunciationRouter();
      await pumpPronunciation(
        tester,
        router: router,
        vocabs: [_v('w1', 'mother')],
        progressRepo: FakeProgressRepository(errorToThrow: Exception('lỗi kiểm tra')),
      );

      expect(find.byKey(const Key('pronunciation-error')), findsOneWidget);
      expect(find.textContaining('Không thể khởi tạo'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);

      await tester.tap(find.text('Thử lại'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.byKey(const Key('pronunciation-error')), findsOneWidget);
    });
  });

  group('ready & phát mẫu', () {
    testWidgets('ready: hiện từ, phiên âm, nghĩa, Nghe mẫu, micro', (tester) async {
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
      );
      expect(find.text('mother'), findsOneWidget);
      expect(find.text('/ˈmʌðər/'), findsOneWidget);
      expect(find.text('mẹ'), findsOneWidget);
      expect(find.byKey(const Key('pronunciationSample')), findsOneWidget);
      expect(find.byKey(const Key('pronunciationMicReady')), findsOneWidget);
    });

    testWidgets('Nghe mẫu: TTS speak đúng từ', (tester) async {
      final tts = RecordingTtsService(<String>[]);
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        tts: tts,
      );
      await tester.tap(find.byKey(const Key('pronunciationSample')));
      await tester.pump();
      expect(tts.spoken, ['mother']);
    });

    testWidgets('thanh trên: nút quay lại → /home', (tester) async {
      final router = _pronunciationRouter();
      await pumpPronunciation(
        tester,
        router: router,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
      );
      await tester.tap(find.byKey(const Key('pronunciationBack')));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
    });
  });

  group('listening', () {
    testWidgets('có nút dừng và Hủy; dừng gọi cancel', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.gate = Completer<SpeechRecognitionOutcome>();
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-listening')));

      expect(find.byKey(const Key('pronunciationStop')), findsOneWidget);
      expect(find.byKey(const Key('pronunciationCancel')), findsOneWidget);
      expect(find.textContaining('Đang nghe… hãy đọc rõ từ mother'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pronunciationStop')));
      await tester.pump();
      expect(speech.cancelCalls, 1);

      speech.gate!.complete(
        const SpeechRecognitionOutcome.success(
          recognizedWords: 'mother',
          confidence: 0.9,
          hasConfidenceRating: true,
        ),
      );
      await _pumpUntil(tester, find.byKey(const Key('pronunciationMicReady')));
    });

    testWidgets('chạm Hủy → cancel + về ready', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.gate = Completer<SpeechRecognitionOutcome>();
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-listening')));

      await tester.tap(find.byKey(const Key('pronunciationCancel')));
      await tester.pump();
      expect(speech.cancelCalls, 1);

      speech.gate!.complete(
        const SpeechRecognitionOutcome.success(
          recognizedWords: 'mother',
          confidence: 0.9,
          hasConfidenceRating: true,
        ),
      );
      await _pumpUntil(tester, find.byKey(const Key('pronunciationMicReady')));
    });
  });

  group('evaluating', () {
    testWidgets('vòng chờ + "Đang chấm điểm…"', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      final mlKit = FakeMlKitLanguageDetectionService(gate: Completer<String>());
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
        mlKit: mlKit,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-evaluating')));
      expect(find.text('Đang chấm điểm…'), findsOneWidget);

      mlKit.gate!.complete('en');
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));
    });
  });

  group('result', () {
    testWidgets('hiện điểm, /100, nhãn mức, hai hàng, ký tự sai có style', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mothers',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));

      expect(find.text('86'), findsOneWidget);
      expect(find.text('/100'), findsOneWidget);
      expect(find.text('Phát âm tốt'), findsOneWidget);

      final richTexts = tester.widgetList<RichText>(find.byType(RichText)).toList();
      // Chỉ lấy các RichText có children (các hàng ký tự do Text.rich dựng);
      // Text thường cũng dựng RichText nội bộ nhưng không có children.
      final rows = richTexts.where(
        (r) => r.text is TextSpan && ((r.text as TextSpan).children?.isNotEmpty ?? false),
      );
      final targetRt = rows.firstWhere((r) => r.text.toPlainText() == 'mother');
      final recognizedRt = rows.firstWhere((r) => r.text.toPlainText() == 'mothers');

      // Text.rich bọc các span con trong một TextSpan wrapper (text null), nên
      // cần duyệt đệ quy để lấy các span ký tự thật.
      List<TextSpan> flattenInline(InlineSpan span) {
        if (span is! TextSpan) return const [];
        final result = <TextSpan>[span];
        for (final child in span.children ?? const <InlineSpan>[]) {
          result.addAll(flattenInline(child));
        }
        return result;
      }

      final targetSpans =
          flattenInline(targetRt.text).where((s) => s.text != null).toList();
      final recognizedSpans =
          flattenInline(recognizedRt.text).where((s) => s.text != null).toList();

      expect(
        targetSpans.every((s) => s.style?.decoration != TextDecoration.underline),
        isTrue,
      );
      final wrongSpans = recognizedSpans
          .where((s) => s.style?.decoration == TextDecoration.underline)
          .toList();
      expect(wrongSpans.length, 1);
      expect(wrongSpans.single.text, 's');
      expect(wrongSpans.single.style!.color, isNotNull);
    });

    testWidgets('giống nhau → 100 xuất sắc + icon tick', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));

      expect(find.text('100'), findsOneWidget);
      expect(find.text('Phát âm xuất sắc'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    });

    testWidgets('ở từ cuối → nhãn "Hoàn thành"', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));

      expect(find.text('Hoàn thành'), findsOneWidget);
    });

    testWidgets('Từ tiếp theo: next sang từ kế tiếp', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother'), _v('w2', 'apple')],
        progress: {
          'w1': _p('w1', score: 50),
          'w2': _p('w2', score: 60),
        },
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));
      expect(find.text('Từ tiếp theo'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pronunciationNext')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(find.byKey(const Key('pronunciationMicReady')), findsOneWidget);
      expect(find.text('apple'), findsOneWidget);
    });

    testWidgets('Thử lại → về ready', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mothers',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));

      await tester.tap(find.byKey(const Key('pronunciationRetryBtn')));
      await tester.pump();
      expect(find.byKey(const Key('pronunciationMicReady')), findsOneWidget);
    });

    testWidgets('ignoredWordCount > 0 → hiện ghi chú bỏ qua từ đọc thừa', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'software software',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'software')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));

      expect(
        find.byKey(const Key('pronunciation-extra-words-note')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Chỉ chấm phần đầu tương ứng với từ cần luyện; phần đọc thừa đã được bỏ qua.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('ignoredWordCount == 0 → không hiện ghi chú', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));

      expect(
        find.byKey(const Key('pronunciation-extra-words-note')),
        findsNothing,
      );
    });
  });

  group('retry', () {
    testWidgets('lowConfidence: đúng câu', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.4,
        hasConfidenceRating: true,
      );
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-retry')));

      expect(find.text('Mình chưa nghe rõ. Hãy đọc lại, gần micro hơn.'), findsOneWidget);
    });

    testWidgets('noSpeech: đúng câu', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const NoSpeechOutcome();
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-retry')));

      expect(find.text('Mình không nghe thấy giọng nói. Hãy đọc to hơn và thử lại.'), findsOneWidget);
    });

    testWidgets('notEnglish: đúng câu', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      final mlKit = FakeMlKitLanguageDetectionService(code: 'vi');
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
        mlKit: mlKit,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-retry')));

      expect(find.text('Không nhận diện được tiếng Anh, hãy thử lại.'), findsOneWidget);
    });
  });

  group('speechProblem', () {
    final cases = <(SpeechProblemType, String)>[
      (
        SpeechProblemType.permissionDenied,
        'Cần quyền micro để chấm phát âm. Hãy bật quyền micro cho VocaBoost (và cho ứng dụng Google) trong Cài đặt, rồi thử lại.',
      ),
      (
        SpeechProblemType.unavailable,
        'Dịch vụ nhận dạng giọng nói của thiết bị không phản hồi hoặc chưa được chọn làm dịch vụ mặc định. Hãy kiểm tra dịch vụ giọng nói của Google (đã cài, đã bật, đã cấp quyền micro, được chọn làm dịch vụ nhận dạng giọng nói) rồi thử lại.',
      ),
      (
        SpeechProblemType.localeUnavailable,
        'Thiết bị chưa hỗ trợ nhận dạng tiếng Anh (en-US). Hãy cài gói ngôn ngữ tiếng Anh cho nhận dạng giọng nói rồi thử lại.',
      ),
      (
        SpeechProblemType.failure,
        'Không nhận dạng được giọng nói. Hãy thử lại.',
      ),
    ];

    for (final (type, expected) in cases) {
      testWidgets('${type.name}: đúng câu', (tester) async {
        final speech = GatedSpeechRecognitionService(<String>[]);
        speech.outcome = switch (type) {
          SpeechProblemType.permissionDenied => const PermissionDeniedOutcome(),
          SpeechProblemType.unavailable => const UnavailableOutcome(),
          SpeechProblemType.localeUnavailable => const LocaleUnavailableOutcome(),
          SpeechProblemType.failure =>
            const SpeechRecognitionOutcome.failure('err'),
        };
        await pumpPronunciation(
          tester,
          vocabs: [_v('w1', 'mother')],
          progress: {'w1': _p('w1')},
          speech: speech,
        );

        await tester.tap(find.byKey(const Key('pronunciationMicReady')));
        await _pumpUntil(tester, find.byKey(const Key('pronunciation-speechproblem')));

        expect(find.text(expected), findsOneWidget);
      });
    }

    testWidgets('unavailable kèm detail → KHÔNG hiện Chi tiết kỹ thuật', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const UnavailableOutcome(detail: 'listen timeout');
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-speechproblem')));

      expect(
        find.byKey(const Key('pronunciation-speechproblem-detail')),
        findsNothing,
      );
      expect(find.textContaining('Chi tiết kỹ thuật'), findsNothing);
      expect(find.textContaining('listen timeout'), findsNothing);
      expect(find.byKey(const Key('pronunciationMicSpeechProblem')), findsOneWidget);
    });

    testWidgets('FailureOutcome chứa chuỗi giả lập → màn lỗi không lộ chuỗi thô',
        (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome =
          const SpeechRecognitionOutcome.failure('EXCEPTION_GIA_LAP_123');
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-speechproblem')));

      expect(find.textContaining('EXCEPTION_GIA_LAP_123'), findsNothing);
      expect(find.textContaining('Chi tiết kỹ thuật'), findsNothing);
      expect(find.text('Không nhận dạng được giọng nói. Hãy thử lại.'),
          findsOneWidget);
      expect(find.byKey(const Key('pronunciationMicSpeechProblem')), findsOneWidget);
    });

    testWidgets('service ném exception chứa chuỗi giả lập → màn lỗi không lộ chuỗi thô',
        (tester) async {
      final speech = _ThrowingSpeechRecognitionService();
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-speechproblem')));

      expect(find.textContaining('EXCEPTION_GIA_LAP_456'), findsNothing);
      expect(find.textContaining('Chi tiết kỹ thuật'), findsNothing);
      expect(find.text('Không nhận dạng được giọng nói. Hãy thử lại.'),
          findsOneWidget);
      expect(find.byKey(const Key('pronunciationMicSpeechProblem')), findsOneWidget);
    });
  });

  group('completed', () {
    testWidgets('Luyện lại + Về trang chủ', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      final router = _pronunciationRouter();
      await pumpPronunciation(
        tester,
        router: router,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));
      await tester.tap(find.byKey(const Key('pronunciationNext')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-completed')));

      expect(find.text('Hoàn thành!'), findsOneWidget);
      expect(find.text('Bạn đã luyện hết các từ trong phiên này.'), findsOneWidget);
      expect(find.byKey(const Key('pronunciationPracticeAgain')), findsOneWidget);
      expect(find.byKey(const Key('pronunciationGoHome')), findsOneWidget);

      // Luyện lại → về ready.
      await tester.tap(find.byKey(const Key('pronunciationPracticeAgain')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciationMicReady')));

      // Lại kết thúc → Về trang chủ.
      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));
      await tester.tap(find.byKey(const Key('pronunciationNext')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-completed')));

      await tester.tap(find.byKey(const Key('pronunciationGoHome')));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
    });
  });

  group('PopScope & thoát (P9-4)', () {
    testWidgets('back gọi exitEarly → sink.accept 1 lần (có ≥1 từ đã chấm)', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      final sink = FakeStudySessionSink();
      final router = _pronunciationRouter();
      await pumpPronunciation(
        tester,
        router: router,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
        sink: sink,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));

      await tester.tap(find.byKey(const Key('pronunciationBack')));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.sessionType, SessionType.pronunciation);
    });

    testWidgets('bấm back hai lần liên tiếp → sink.accept chỉ được gọi 1 lần', (tester) async {
      final speech = GatedSpeechRecognitionService(<String>[]);
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'mother',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      final sink = FakeStudySessionSink();
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        speech: speech,
        sink: sink,
      );

      await tester.tap(find.byKey(const Key('pronunciationMicReady')));
      await _pumpUntil(tester, find.byKey(const Key('pronunciation-result')));

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sink.accepted, hasLength(1));

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sink.accepted, hasLength(1));
    });

    testWidgets('thoát khi chưa chấm từ nào → không accept', (tester) async {
      final sink = FakeStudySessionSink();
      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother')],
        progress: {'w1': _p('w1')},
        sink: sink,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sink.accepted, isEmpty);
    });
  });
  group('không overflow ở 360×640 textScale 1.3 (P14a-1)', () {
    testWidgets('ready view không exception (từ đã học + nút mẫu/micro)', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpPronunciation(
        tester,
        vocabs: [_v('w1', 'mother'), _v('w2', 'father')],
        progress: {'w1': _p('w1'), 'w2': _p('w2')},
      );
      await _pumpUntil(tester, find.byKey(const Key('pronunciationMicReady')));
      expect(tester.takeException(), isNull);
    });
  });


  group('chế độ một từ', () {
    GoRouter wordRouter() => GoRouter(
          initialLocation: '/pronunciation/word/w2',
          routes: [
            GoRoute(path: '/home', builder: (_, _) => const _MarkerScaffold('HOME')),
            GoRoute(path: '/topics', builder: (_, _) => const _MarkerScaffold('TOPICS')),
            GoRoute(
              path: '/pronunciation/word/:wordId',
              builder: (context, state) => PronunciationScreen(
                wordId: state.pathParameters['wordId']!,
              ),
            ),
          ],
        );

    testWidgets('chỉ hiện từ đích đã học, không hiện từ khác', (tester) async {
      await pumpPronunciation(
        tester,
        router: wordRouter(),
        vocabs: [_v('w1', 'mother'), _v('w2', 'father')],
        progress: {'w1': _p('w1'), 'w2': _p('w2')},
      );
      await _pumpUntil(tester, find.byKey(const Key('pronunciationMicReady')));
      expect(find.text('father'), findsOneWidget);
      expect(find.text('mother'), findsNothing);
    });

    testWidgets('từ đích chưa học → thông điệp rỗng riêng', (tester) async {
      await pumpPronunciation(
        tester,
        router: wordRouter(),
        vocabs: [_v('w1', 'mother'), _v('w2', 'father')],
        progress: {'w1': _p('w1')},
      );
      expect(find.byKey(const Key('pronunciation-empty')), findsOneWidget);
      expect(find.textContaining('Bạn chưa học từ này'), findsOneWidget);
    });
  });

}




