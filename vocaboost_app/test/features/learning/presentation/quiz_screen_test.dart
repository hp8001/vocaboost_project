import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/widgets/app_progress_bar.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/quiz_engine.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/quiz_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Vocabulary vocab({required String id, required String meaning}) => Vocabulary(
      id: id,
      word: id,
      meaning: meaning,
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: 'family',
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: true,
    );

WordProgress makeProgress({required String wordId, DateTime? next}) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: next ?? DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 3,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: false,
      lastPronunciationConfidence: 0.9,
    );

List<Vocabulary> fourFamilyWords() => [
      vocab(id: 'w1', meaning: 'mẹ'),
      vocab(id: 'w2', meaning: 'bố'),
      vocab(id: 'w3', meaning: 'chị gái'),
      vocab(id: 'w4', meaning: 'bà'),
    ];

Map<String, WordProgress> fourDueProgress() => {
      'w1': makeProgress(
          wordId: 'w1', next: DateTime.utc(2026, 11, 18, 8, 0)),
      'w2': makeProgress(
          wordId: 'w2', next: DateTime.utc(2026, 11, 19, 8, 0)),
      'w3': makeProgress(
          wordId: 'w3', next: DateTime.utc(2026, 11, 20, 0, 0)),
      'w4': makeProgress(
          wordId: 'w4', next: DateTime.utc(2026, 11, 20, 6, 0)),
    };

final t0 = DateTime.utc(2026, 11, 20, 8, 0);

Future<void> pumpQuiz(
  WidgetTester tester, {
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  FakeStudySessionSink? sink,
  FakeTtsService? tts,
  GoRouter? router,
}) async {
  final r = router ??
      GoRouter(
        initialLocation: '/quiz/mc',
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('HOME'))),
          ),
          GoRoute(
            path: '/topics',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('TOPICS'))),
          ),
          GoRoute(
            path: '/quiz/mc',
            builder: (_, _) => const QuizScreen(mode: QuizMode.multipleChoice),
          ),
        ],
      );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        vocabularyRepositoryProvider.overrideWithValue(
          vocab ?? FakeVocabularyRepository(vocabularies: fourFamilyWords()),
        ),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(
            topics: topicsForVocabs(vocab?.vocabularies ?? fourFamilyWords()),
          ),
        ),
        progressRepositoryProvider.overrideWithValue(
          progress ?? FakeProgressRepository(progressByWord: fourDueProgress()),
        ),
        studySessionSinkProvider.overrideWithValue(
          sink ?? FakeStudySessionSink(),
        ),
        nowProvider.overrideWithValue(() => t0),
        ttsServiceProvider.overrideWithValue(tts ?? FakeTtsService()),
        quizRandomProvider.overrideWithValue(math.Random(42)),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  group('câu hỏi (L14 question)', () {
    testWidgets('hiện thẻ câu hỏi, đếm n/N, thanh tiến độ, 4 đáp án A–D',
        (tester) async {
      await pumpQuiz(tester);
      await settle(tester);

      expect(find.text('Chọn nghĩa đúng của từ'), findsOneWidget);
      expect(find.text('w1'), findsOneWidget);
      expect(find.text('/ipa/'), findsOneWidget);
      expect(find.text('1/4'), findsOneWidget);
      // P-FIX P7b-2b: trailing '1/4' phải một dòng.
      final renderN = tester.renderObject<RenderParagraph>(find.text('1/4'));
      final painterN = TextPainter(
        text: TextSpan(text: 'Ag', style: renderN.text.style),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(renderN.size.height, closeTo(painterN.height, 0.5));
      expect(find.byType(AppProgressBar), findsOneWidget);
      for (final letter in ['A', 'B', 'C', 'D']) {
        expect(find.text(letter), findsOneWidget);
      }
      expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
    });

    testWidgets('trả lời đúng: Chính xác! + Tiếp tục; tiếp tục sang câu 2',
        (tester) async {
      // Viewport cao để nút "Tiếp tục" nằm trong màn hình (không cần cuộn).
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await pumpQuiz(tester);
      await settle(tester);

      await tester.tap(find.text('mẹ'));
      await tester.pump();
      expect(find.text('Chính xác!'), findsOneWidget);
      expect(find.text('Tiếp tục'), findsOneWidget);
      expect(find.text('1/4'), findsOneWidget);

      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      expect(find.text('2/4'), findsOneWidget);
      expect(find.text('Chính xác!'), findsNothing);
    });

    testWidgets('loa phát từ qua TTS', (tester) async {
      final tts = FakeTtsService();
      await pumpQuiz(tester, tts: tts);
      await settle(tester);

      await tester.tap(find.byIcon(Icons.volume_up_outlined));
      await tester.pump();
      expect(tts.spoken, ['w1']);
    });
  });

  group('trả lời sai (L14 wrong)', () {
    testWidgets('hiện feedback sai + nút Tiếp tục', (tester) async {
      await pumpQuiz(tester);
      await settle(tester);

      await tester.tap(find.text('bố'));
      await tester.pump();
      expect(find.text('Chưa đúng. Đáp án đúng: mẹ'), findsOneWidget);
      expect(find.text('Tiếp tục'), findsOneWidget);
    });
  });

  group('trống & lỗi & hoàn thành', () {
    testWidgets('empty: Hãy học thêm từ + Học từ mới → /topics',
        (tester) async {
      await pumpQuiz(tester, progress: FakeProgressRepository());
      await settle(tester);
      expect(find.text('Hãy học thêm từ'), findsOneWidget);

      await tester.tap(find.text('Học từ mới'));
      await settle(tester);
      expect(find.text('TOPICS'), findsOneWidget);
    });

    testWidgets('offline-exception → lỗi + Thử lại', (tester) async {
      final vocabRepo =
          FakeVocabularyRepository(vocabularies: fourFamilyWords());
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();
      await pumpQuiz(
        tester,
        vocab: vocabRepo,
        progress: FakeProgressRepository(progressByWord: fourDueProgress()),
      );
      await settle(tester);
      expect(find.textContaining('Chưa có dữ liệu offline'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });

    testWidgets('hoàn thành → recap + Về Trang chủ → /home', (tester) async {
      // Viewport cao để các nút "Tiếp tục" nằm trong màn hình.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await pumpQuiz(tester);
      await settle(tester);

      const meanings = ['mẹ', 'bố', 'chị gái', 'bà'];
      for (var i = 0; i < meanings.length; i++) {
        await tester.tap(find.text(meanings[i]));
        await tester.pump();
        if (i < meanings.length - 1) {
          await tester.tap(find.text('Tiếp tục'));
          await tester.pump();
        }
      }
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();

      expect(find.text('Hoàn thành phiên học'), findsOneWidget);
      expect(find.text('Về Trang chủ'), findsOneWidget);

      await tester.tap(find.text('Về Trang chủ'));
      await settle(tester);
      expect(find.text('HOME'), findsOneWidget);
    });
  });

  group('điều hướng', () {
    testWidgets('Back hệ thống sau khi trả lời: sink 1 lần và về /home',
        (tester) async {
      final sink = FakeStudySessionSink();
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('HOME'))),
          ),
          GoRoute(
            path: '/quiz/mc',
            builder: (_, _) => const QuizScreen(mode: QuizMode.multipleChoice),
          ),
        ],
      );
      await pumpQuiz(tester, sink: sink, router: router);
      await settle(tester);

      router.push('/quiz/mc');
      await settle(tester);
      await tester.tap(find.text('mẹ'));
      await tester.pump();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();

      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.sessionType, SessionType.quiz);
      expect(router.state.matchedLocation, '/home');
    });

    testWidgets('X trên AppTopBar sau khi trả lời → về /home', (tester) async {
      final sink = FakeStudySessionSink();
      await pumpQuiz(tester, sink: sink);
      await settle(tester);

      await tester.tap(find.text('mẹ'));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.close));
      await settle(tester);
      await settle(tester);

      expect(sink.accepted, hasLength(1));
      expect(find.text('HOME'), findsOneWidget);
    });
  });

  group('không overflow ở 360×640 textScale 1.3', () {
    testWidgets('question / correct / wrong / empty / error', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpQuiz(tester);
      await settle(tester);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('mẹ'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await pumpQuiz(tester);
      await settle(tester);
      await tester.tap(find.text('bố'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await pumpQuiz(tester, progress: FakeProgressRepository());
      await settle(tester);
      expect(tester.takeException(), isNull);

      final vocabRepo =
          FakeVocabularyRepository(vocabularies: fourFamilyWords());
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();
      await pumpQuiz(
        tester,
        vocab: vocabRepo,
        progress: FakeProgressRepository(progressByWord: fourDueProgress()),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}


