import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/constants/asset_paths.dart';
import 'package:vocaboost_app/core/widgets/app_button.dart';
import 'package:vocaboost_app/core/widgets/app_card.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/utils/date_utils.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress_mapper.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/review_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/topic_list_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress makeProgress({String wordId = 'w1', DateTime? next}) =>
    WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: next ?? DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 2,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: false,
      lastPronunciationConfidence: 0.9,
    );

Map<String, WordProgress> defaultProgress() => {
  'w1': makeProgress(wordId: 'w1'),
  'w2': makeProgress(wordId: 'w2', next: DateTime.utc(2026, 11, 19, 9, 0)),
};

final t0 = DateTime.utc(2026, 11, 20, 8, 0);

Future<void> pumpReview(
  WidgetTester tester, {
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  FakeStudySessionSink? sink,
  GoRouter? router,
}) async {
  final r = router ??
      GoRouter(
        initialLocation: '/review',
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
            path: '/review',
            builder: (_, _) => const ReviewScreen(),
          ),
        ],
      );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        vocabularyRepositoryProvider.overrideWithValue(
          vocab ??
              FakeVocabularyRepository(
                vocabularies: [
                  makeVocabulary(id: 'w1'),
                  makeVocabulary(id: 'w2', word: 'father'),
                ],
              ),
        ),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(
            topics: topicsForVocabs(
              vocab?.vocabularies ??
                  [
                    makeVocabulary(id: 'w1'),
                    makeVocabulary(id: 'w2', word: 'father'),
                  ],
            ),
          ),
        ),
        progressRepositoryProvider.overrideWithValue(
          progress ?? FakeProgressRepository(progressByWord: defaultProgress()),
        ),
        studySessionSinkProvider.overrideWithValue(sink ?? FakeStudySessionSink()),
        nowProvider.overrideWithValue(() => t0),
        ttsServiceProvider.overrideWithValue(FakeTtsService()),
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
  group('mặt trước & đếm Còn N từ', () {
    testWidgets('hiện từ, hint, đếm theo công thức total - index', (tester) async {
      await pumpReview(tester);
      await settle(tester);
      expect(find.text('mother'), findsOneWidget);
      expect(find.text('Chạm để lật thẻ'), findsOneWidget);
      expect(find.text('Còn 2 từ'), findsOneWidget);
      // P-FIX P7b-2b: trailing 'Còn 2 từ' phải một dòng.
      final render2 = tester.renderObject<RenderParagraph>(find.text('Còn 2 từ'));
      final painter2 = TextPainter(
        text: TextSpan(text: 'Ag', style: render2.text.style),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(render2.size.height, closeTo(painter2.height, 0.5));
      expect(find.text('Tốt'), findsNothing);
    });

    testWidgets('loa không lật thẻ', (tester) async {
      await pumpReview(tester);
      await settle(tester);
      await tester.tap(find.byIcon(Icons.volume_up_outlined));
      await tester.pump();
      expect(find.text('Chạm để lật thẻ'), findsOneWidget);
      expect(find.text('Tốt'), findsNothing);
    });
  });

  group('lật & chấm', () {
    testWidgets('mặt sau hiện 4 nút rating', (tester) async {
      await pumpReview(tester);
      await settle(tester);
      await tester.tap(find.text('mother'));
      await tester.pump();
      expect(find.text('Học lại'), findsOneWidget);
      expect(find.text('Khó'), findsOneWidget);
      expect(find.text('Tốt'), findsOneWidget);
      expect(find.text('Dễ'), findsOneWidget);
    });

    testWidgets('sau khi chấm: Ôn tiếp từ nextReviewDate đã lưu, Còn N từ giữ nguyên, Tiếp tục', (tester) async {
      await pumpReview(tester);
      await settle(tester);
      await tester.tap(find.text('mother'));
      await tester.pump();
      await tester.tap(find.text('Tốt'));
      await tester.pump();

      final expected = WordProgressMapper.applyReview(
        makeProgress(wordId: 'w1'),
        wordId: 'w1',
        topicId: 'family',
        rating: 3,
        now: t0,
      );
      expect(
        find.text('Ôn tiếp: ${formatVietnamDate(expected.nextReviewDate)}'),
        findsOneWidget,
      );
      expect(find.text('Tiếp tục'), findsOneWidget);
      expect(find.text('Tốt'), findsNothing);
      expect(find.text('Còn 2 từ'), findsOneWidget);

      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      expect(find.text('Còn 1 từ'), findsOneWidget);
    });

    testWidgets('hoàn thành → recap + Xong về /home', (tester) async {
      await pumpReview(tester);
      await settle(tester);
      await tester.tap(find.text('mother'));
      await tester.pump();
      await tester.tap(find.text('Tốt'));
      await tester.pump();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      await tester.tap(find.text('father'));
      await tester.pump();
      await tester.tap(find.text('Dễ'));
      await tester.pump();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();

      expect(find.text('Hoàn thành phiên học'), findsOneWidget);
      await tester.tap(find.text('Xong'));
      await settle(tester);
      expect(find.text('HOME'), findsOneWidget);
    });
  });

  group('bề rộng nút Tiếp tục', () {
    testWidgets('ở 360dp, bề rộng = 360 - 32', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await pumpReview(tester);
      await settle(tester);
      await tester.tap(find.text('mother'));
      await tester.pump();
      await tester.tap(find.text('Tốt'));
      await tester.pump();

      final button = find.widgetWithText(AppButton, 'Tiếp tục');
      expect(button, findsOneWidget);
      expect(tester.getSize(button).width, 360 - 32);
    });
  });

  group('trống & lỗi', () {
    testWidgets('trống: Hết từ cần ôn hôm nay + Học từ mới → /topics', (tester) async {
      await pumpReview(tester, progress: FakeProgressRepository());
      await settle(tester);
      expect(find.text('Hết từ cần ôn hôm nay'), findsOneWidget);
      // P14a-2 bổ sung: trạng thái hết từ dùng logo thật, không còn ô icon giả.
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(1));
      expect((images.single.image as AssetImage).assetName, AssetPaths.logo);
      expect(images.single.excludeFromSemantics, isTrue);
      expect(find.byIcon(Icons.image_outlined), findsNothing);
      await tester.tap(find.text('Học từ mới'));
      await settle(tester);
      expect(find.text('TOPICS'), findsOneWidget);
    });

    testWidgets('offline-exception → lỗi + Thử lại', (tester) async {
      final vocabRepo = FakeVocabularyRepository(
        vocabularies: [makeVocabulary(id: 'w1')],
      );
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();
      await pumpReview(
        tester,
        vocab: vocabRepo,
        progress: FakeProgressRepository(progressByWord: {'w1': makeProgress()}),
      );
      await settle(tester);
      expect(find.textContaining('Chưa có dữ liệu offline'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });
  });

  group('điều hướng', () {
    testWidgets('Back hệ thống sau khi chấm: sink đúng 1 lần và trở về /home', (tester) async {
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
            path: '/topics',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('TOPICS'))),
          ),
          GoRoute(
            path: '/review',
            builder: (_, _) => const ReviewScreen(),
          ),
        ],
      );
      await pumpReview(tester, sink: sink, router: router);
      await settle(tester);

      router.push('/review');
      await settle(tester);
      await tester.tap(find.text('mother'));
      await tester.pump();
      await tester.tap(find.text('Tốt'));
      await tester.pump();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();

      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.sessionType, SessionType.review);
      expect(router.state.matchedLocation, '/home');
    });

    testWidgets('mở thẳng /review → Back → /home', (tester) async {
      await pumpReview(tester);
      await settle(tester);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('ngăn xếp /topics -> /review: Học từ mới → go /topics, canPop=false', (tester) async {
      final router = GoRouter(
        initialLocation: '/topics',
        routes: [
          GoRoute(
            path: '/topics',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('TOPICS'))),
          ),
          GoRoute(
            path: '/review',
            builder: (_, _) => const ReviewScreen(),
          ),
        ],
      );
      await pumpReview(tester, router: router, progress: FakeProgressRepository());
      await settle(tester);
      expect(router.state.matchedLocation, '/topics');

      router.push('/review');
      await settle(tester);
      expect(router.state.matchedLocation, '/review');
      expect(find.text('Hết từ cần ôn hôm nay'), findsOneWidget);

      await tester.tap(find.text('Học từ mới'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');
      expect(router.canPop(), isFalse);
    });
  });

  group('không overflow ở 360×640 textScale 1.3', () {
    testWidgets('front / back+rating / after-rated / empty / error', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpReview(tester);
      await settle(tester);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('mother'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Tốt'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await pumpReview(tester, progress: FakeProgressRepository());
      await settle(tester);
      expect(tester.takeException(), isNull);

      final vocabRepo = FakeVocabularyRepository(
        vocabularies: [makeVocabulary(id: 'w1')],
      );
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();
      await pumpReview(
        tester,
        vocab: vocabRepo,
        progress: FakeProgressRepository(progressByWord: {'w1': makeProgress()}),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
  group('kích thước thẻ', () {
    testWidgets('mặt trước/mặt sau = màn − 32, cao 360', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await pumpReview(tester);
      await settle(tester);

      final frontSize = tester.getSize(find.byType(AppCard));
      expect(frontSize.width, 328);
      expect(frontSize.height, 360);

      await tester.tap(find.text('mother'));
      await tester.pump();

      final backSize = tester.getSize(find.byType(AppCard));
      expect(backSize.width, 328);
      expect(backSize.height, 360);
    });
  });

  group('tab Ôn tập', () {
    testWidgets('nút tab index 2 → /review', (tester) async {
      final router = GoRouter(
        initialLocation: '/topics',
        routes: [
          GoRoute(
            path: '/topics',
            builder: (_, _) => const TopicListScreen(),
          ),
          GoRoute(
            path: '/review',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('REVIEW'))),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            topicRepositoryProvider.overrideWithValue(
              FakeTopicRepository(topics: [makeTopic()]),
            ),
            vocabularyRepositoryProvider.overrideWithValue(
              FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
            ),
            progressRepositoryProvider.overrideWithValue(FakeProgressRepository()),
            authStateProvider.overrideWith((ref) => Stream.value('u1')),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await settle(tester);
      await tester.tap(find.text('Ôn tập'));
      await settle(tester);
      expect(router.state.matchedLocation, '/review');
    });
  });
}
