import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/core/widgets/app_card.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/flashcard_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Future<void> pumpScreen(
  WidgetTester tester, {
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  FakeStudySessionSink? sink,
  FakeTtsService? tts,
}) async {
  final router = GoRouter(
    initialLocation: '/learn/family',
    routes: [
      GoRoute(
        path: '/learn/:topicId',
        builder: (context, state) => const FlashcardScreen(topicId: 'family'),
      ),
      GoRoute(
        path: '/topics/:topicId',
        builder: (context, state) =>
            const Scaffold(body: Center(child: Text('TOPICS'))),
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
                  makeVocabulary(id: 'w1', word: 'mother'),
                  makeVocabulary(id: 'w2', word: 'father'),
                ],
              ),
        ),
        progressRepositoryProvider.overrideWithValue(
          progress ?? FakeProgressRepository(),
        ),
        studySessionSinkProvider.overrideWithValue(
          sink ?? FakeStudySessionSink(),
        ),
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 20, 8, 0)),
        ttsServiceProvider.overrideWithValue(tts ?? FakeTtsService()),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(topics: [makeTopic(nameVi: 'Gia đình')]),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
}

/// Tránh pumpAndSettle khi còn spinner/animation (vô hạn).
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Lật thẻ: đổi mặt tức thì (đã bỏ animation xoay) — chỉ cần pump một frame.
Future<void> settleFlip(WidgetTester tester) async {
  await tester.pump();
}

void main() {
  testWidgets('mặt trước: từ lớn, hint lật thẻ, đếm k/N, chưa có nút rating',
      (tester) async {
    await pumpScreen(tester);
    await settle(tester);

    expect(find.text('mother'), findsOneWidget);
    expect(find.text('Chạm để lật thẻ'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('Tốt'), findsNothing);
    expect(find.text('Dễ'), findsNothing);
  });

  testWidgets('chạm lật → mặt sau hiện IPA/từ loại/nghĩa/ví dụ + 4 nút rating',
      (tester) async {
    await pumpScreen(tester);
    await settle(tester);

    await tester.tap(find.text('mother'));
    await settleFlip(tester);

    expect(find.text('Chạm để lật thẻ'), findsNothing);
    expect(find.text('/ˈmʌðər/'), findsOneWidget);
    expect(find.text('danh từ'), findsOneWidget);
    expect(find.text('mẹ'), findsOneWidget);
    expect(find.text('My mother cooks dinner.'), findsOneWidget);
    expect(find.text('Mẹ tôi nấu bữa tối.'), findsOneWidget);
    expect(find.text('Học lại'), findsOneWidget);
    expect(find.text('Khó'), findsOneWidget);
    expect(find.text('Tốt'), findsOneWidget);
    expect(find.text('Dễ'), findsOneWidget);
  });

  testWidgets('nút loa phát âm từ hiện tại', (tester) async {
    final tts = FakeTtsService();
    await pumpScreen(tester, tts: tts);
    await settle(tester);

    await tester.tap(find.byIcon(Icons.volume_up_outlined).first);
    expect(tts.spoken, ['mother']);
  });

  testWidgets('hoàn thành phiên → thẻ tổng kết + Xong quay lại /topics/:topicId',
      (tester) async {
    final sink = FakeStudySessionSink();
    await pumpScreen(tester, sink: sink);
    await settle(tester);

    await tester.tap(find.text('mother'));
    await settleFlip(tester);
    await tester.tap(find.text('Tốt'));
    await settleFlip(tester);

    await tester.tap(find.text('father'));
    await settleFlip(tester);
    await tester.tap(find.text('Dễ'));
    await settleFlip(tester);

    expect(find.text('Hoàn thành phiên học'), findsOneWidget);
    expect(find.text('Từ đã học'), findsOneWidget);
    expect(sink.accepted, hasLength(1));
    expect(sink.accepted.single.wordsStudied, 2);
    expect(sink.accepted.single.correctCount, 2);

    await tester.tap(find.text('Xong'));
    await settle(tester);
    expect(find.text('TOPICS'), findsOneWidget);
  });

  testWidgets('thoát giữa chừng bằng nút quay lại đẩy summary một lần',
      (tester) async {
    final sink = FakeStudySessionSink();
    await pumpScreen(tester, sink: sink);
    await settle(tester);

    await tester.tap(find.text('mother'));
    await settleFlip(tester);
    await tester.tap(find.text('Khó'));
    await settleFlip(tester);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester);
    expect(sink.accepted, hasLength(1));
    expect(sink.accepted.single.wordsStudied, 1);
    expect(sink.accepted.single.correctCount, 1);
  });

  testWidgets('lỗi OfflineDataUnavailableException → thông điệp offline + Thử lại',
      (tester) async {
    final vocab = FakeVocabularyRepository(
      errorToThrow: const OfflineDataUnavailableException(),
      vocabularies: [
        makeVocabulary(id: 'w1', word: 'mother'),
      ],
    );
    await pumpScreen(tester, vocab: vocab);
    await settle(tester);

    expect(
      find.text('Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'),
      findsOneWidget,
    );
    expect(find.text('Thử lại'), findsOneWidget);

    vocab.errorToThrow = null;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    await settle(tester);
    expect(find.text('mother'), findsOneWidget);
  });

  // ── P7a-1b: kích thước thẻ + chống overflow ──

  Future<void> pumpAtSize(
    WidgetTester tester, {
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  WordProgress progress({required String state, required double stability}) =>
      WordProgress(
        wordId: 'w1',
        topicId: 'family',
        stability: stability,
        difficulty: 5.0,
        nextReviewDate: DateTime.utc(2026, 11, 30),
        lastReviewDate: DateTime.utc(2026, 11, 20),
        totalReviews: 3,
        correctReviews: 3,
        state: state,
        lastRating: 3,
        pronunciationBestScore: 0,
        isWeak: false,
      );

  testWidgets('kích thước thẻ = màn − 32 và cao 360 (cả hai mặt)', (tester) async {
    await pumpAtSize(tester);
    await pumpScreen(tester);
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

  testWidgets('không overflow ở 360×640: front/back/completed/error/empty', (tester) async {
    await pumpAtSize(tester);

    await pumpScreen(tester);
    await settle(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('mother'));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Tốt'));
    await tester.pump();
    await tester.tap(find.text('father'));
    await tester.pump();
    await tester.tap(find.text('Dễ'));
    await tester.pump();
    expect(find.text('Hoàn thành phiên học'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final vocabErr = FakeVocabularyRepository(
      errorToThrow: const OfflineDataUnavailableException(),
      vocabularies: [makeVocabulary(id: 'w1', word: 'mother')],
    );
    await pumpScreen(tester, vocab: vocabErr);
    await settle(tester);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final allProgress = {
      'w1': progress(state: 'review', stability: 12),
      'w2': progress(state: 'review', stability: 12),
    };
    await pumpScreen(
      tester,
      progress: FakeProgressRepository(progressByWord: allProgress),
    );
    await settle(tester);
    expect(find.text('Bạn đã học hết từ mới trong chủ đề này.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('không overflow khi textScaleFactor 1.3 ở 360×640', (tester) async {
    await pumpAtSize(tester, textScale: 1.3);

    await pumpScreen(tester);
    await settle(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('mother'));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Tốt'));
    await tester.pump();
    await tester.tap(find.text('father'));
    await tester.pump();
    await tester.tap(find.text('Dễ'));
    await tester.pump();
    expect(find.text('Hoàn thành phiên học'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // ── P7a-1b: điều hướng + PopScope ──

  Future<GoRouter> pumpNavScreen(
    WidgetTester tester, {
    FakeStudySessionSink? sink,
  }) async {
    final router = GoRouter(
      initialLocation: '/topics',
      routes: [
        GoRoute(
          path: '/topics',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('TOPICS_ROOT'))),
        ),
        GoRoute(
          path: '/topics/:topicId',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('TOPICS_FAMILY'))),
        ),
        GoRoute(
          path: '/learn/:topicId',
          builder: (context, state) => FlashcardScreen(
            topicId: state.pathParameters['topicId']!,
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value('u1')),
          vocabularyRepositoryProvider.overrideWithValue(
            FakeVocabularyRepository(
              vocabularies: [
                makeVocabulary(id: 'w1', word: 'mother'),
                makeVocabulary(id: 'w2', word: 'father'),
              ],
            ),
          ),
          progressRepositoryProvider.overrideWithValue(FakeProgressRepository()),
          studySessionSinkProvider.overrideWithValue(
            sink ?? FakeStudySessionSink(),
          ),
          nowProvider.overrideWithValue(
            () => DateTime.utc(2026, 11, 20, 8, 0),
          ),
          ttsServiceProvider.overrideWithValue(FakeTtsService()),
          topicRepositoryProvider.overrideWithValue(
            FakeTopicRepository(topics: [makeTopic(nameVi: 'Gia đình')]),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    return router;
  }

  testWidgets('điều hướng: push learn → Xong (pop) về /topics/family → Back về /topics', (tester) async {
    final router = await pumpNavScreen(tester);
    await settle(tester);

    router.push('/topics/family');
    await settle(tester);
    router.push('/learn/family');
    await settle(tester);

    await tester.tap(find.text('mother'));
    await tester.pump();
    await tester.tap(find.text('Tốt'));
    await tester.pump();
    await tester.tap(find.text('father'));
    await tester.pump();
    await tester.tap(find.text('Dễ'));
    await tester.pump();

    await tester.tap(find.text('Xong'));
    await settle(tester);
    expect(router.state.matchedLocation, '/topics/family');

    // Back hệ thống (đi qua Navigator.maybePop như phím Back của hệ điều hành).
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, '/topics');
  });

  testWidgets('PopScope: phiên dở dang → Back hệ thống → sink đúng 1 lần và về /topics/family', (tester) async {
    final sink = FakeStudySessionSink();
    final router = await pumpNavScreen(tester, sink: sink);
    await settle(tester);

    router.push('/topics/family');
    await settle(tester);
    router.push('/learn/family');
    await settle(tester);

    await tester.tap(find.text('mother'));
    await tester.pump();
    await tester.tap(find.text('Khó'));
    await tester.pump();

    // Back hệ thống (đi qua Navigator.maybePop như phím Back của hệ điều hành).
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pumpAndSettle();

    expect(sink.accepted, hasLength(1));
    expect(sink.accepted.single.wordsStudied, 1);
    expect(router.state.matchedLocation, '/topics/family');
  });

  testWidgets('PopScope: sau khi hoàn thành → Back hệ thống → sink vẫn 1 lần', (tester) async {
    final sink = FakeStudySessionSink();
    final router = await pumpNavScreen(tester, sink: sink);
    await settle(tester);

    router.push('/topics/family');
    await settle(tester);
    router.push('/learn/family');
    await settle(tester);

    await tester.tap(find.text('mother'));
    await tester.pump();
    await tester.tap(find.text('Tốt'));
    await tester.pump();
    await tester.tap(find.text('father'));
    await tester.pump();
    await tester.tap(find.text('Dễ'));
    await tester.pump();
    expect(find.text('Hoàn thành phiên học'), findsOneWidget);

    // Back hệ thống (đi qua Navigator.maybePop như phím Back của hệ điều hành).
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pumpAndSettle();

    expect(sink.accepted, hasLength(1));
    expect(router.state.matchedLocation, '/topics/family');
  });

  testWidgets('nút loa không lật thẻ', (tester) async {
    await pumpScreen(tester);
    await settle(tester);
    expect(find.text('Chạm để lật thẻ'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.volume_up_outlined));
    await tester.pump();
    expect(find.text('Chạm để lật thẻ'), findsOneWidget);
    expect(find.text('Tốt'), findsNothing);
    expect(find.text('Dễ'), findsNothing);
  });

  group('Chế độ một từ (wordId) — P10-2b', () {
    Future<void> pumpWordScreen(
      WidgetTester tester, {
      required String wordId,
      FakeVocabularyRepository? vocab,
      FakeProgressRepository? progress,
      FakeStudySessionSink? sink,
    }) async {
      final router = GoRouter(
        initialLocation: '/learn/family/word/$wordId',
        routes: [
          GoRoute(
            path: '/learn/:topicId/word/:wordId',
            builder: (context, state) => FlashcardScreen(
              topicId: state.pathParameters['topicId']!,
              wordId: state.pathParameters['wordId']!,
            ),
          ),
          GoRoute(
            path: '/topics/:topicId',
            builder: (context, state) => const Scaffold(
              body: Center(child: Text('TOPICS')),
            ),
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
                      makeVocabulary(id: 'w1', word: 'mother'),
                      makeVocabulary(id: 'w2', word: 'father'),
                    ],
                  ),
            ),
            progressRepositoryProvider.overrideWithValue(
              progress ?? FakeProgressRepository(),
            ),
            studySessionSinkProvider.overrideWithValue(
              sink ?? FakeStudySessionSink(),
            ),
            nowProvider.overrideWithValue(
              () => DateTime.utc(2026, 11, 20, 8, 0),
            ),
            ttsServiceProvider.overrideWithValue(FakeTtsService()),
            topicRepositoryProvider.overrideWithValue(
              FakeTopicRepository(topics: [makeTopic(nameVi: 'Gia đình')]),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
    }

    WordProgress storedOther(String wordId) => WordProgress(
          wordId: wordId,
          topicId: 'family',
          stability: 5.0,
          difficulty: 4.0,
          nextReviewDate: DateTime.utc(2026, 12, 1),
          lastReviewDate: DateTime.utc(2026, 11, 1),
          totalReviews: 2,
          correctReviews: 2,
          state: 'review',
          lastRating: 4,
          pronunciationBestScore: 0,
          isWeak: false,
        );

    testWidgets('hiển thị đúng từ duy nhất, không hiện từ khác', (tester) async {
      await pumpWordScreen(tester, wordId: 'w2');
      await settle(tester);

      expect(find.text('father'), findsOneWidget);
      expect(find.text('mother'), findsNothing);
      expect(find.text('1/1'), findsOneWidget);
    });

    testWidgets('từ đã có progress → thông điệp rỗng một từ', (tester) async {
      await pumpWordScreen(
        tester,
        wordId: 'w2',
        progress: FakeProgressRepository(
          progressByWord: {'w2': storedOther('w2')},
        ),
      );
      await settle(tester);

      expect(
        find.text('Từ này đã được học hoặc không còn khả dụng.'),
        findsOneWidget,
      );
    });

    testWidgets('từ không tồn tại → thông điệp rỗng một từ', (tester) async {
      await pumpWordScreen(tester, wordId: 'w99');
      await settle(tester);

      expect(
        find.text('Từ này đã được học hoặc không còn khả dụng.'),
        findsOneWidget,
      );
    });

    testWidgets('học xong → Hoàn thành → Xong về /topics/family, sink wordsStudied=1', (tester) async {
      final sink = FakeStudySessionSink();
      await pumpWordScreen(tester, wordId: 'w2', sink: sink);
      await settle(tester);

      await tester.tap(find.text('father'));
      await settleFlip(tester);
      await tester.tap(find.text('Dễ'));
      await settleFlip(tester);

      expect(find.text('Hoàn thành phiên học'), findsOneWidget);
      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.wordsStudied, 1);

      await tester.tap(find.text('Xong'));
      await settle(tester);
      expect(find.text('TOPICS'), findsOneWidget);
    });
  });
}
