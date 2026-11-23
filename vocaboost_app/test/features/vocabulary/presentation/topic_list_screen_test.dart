import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/widgets/app_progress_bar.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/topic_list_screen.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/vocab_list_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress _progress(String wordId) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 16,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 11, 30),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: 3,
      correctReviews: 3,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

List<Vocabulary> _tenWords() =>
    [for (var i = 1; i <= 10; i++) makeVocabulary(id: 'w$i', word: 'word$i')];

Future<GoRouter> pumpGrid(
  WidgetTester tester, {
  FakeTopicRepository? topics,
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  GoRouter? router,
}) async {
  final r = router ??
      GoRouter(
        initialLocation: '/topics',
        routes: [
          GoRoute(path: '/topics', builder: (_, _) => const TopicListScreen()),
          GoRoute(
            path: '/topics/:topicId',
            builder: (_, _) => const VocabListScreen(topicId: 'family'),
          ),
        ],
      );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        topicRepositoryProvider.overrideWithValue(
          topics ?? FakeTopicRepository(topics: [makeTopic(totalWords: 10)]),
        ),
        vocabularyRepositoryProvider.overrideWithValue(
          vocab ?? FakeVocabularyRepository(vocabularies: _tenWords()),
        ),
        progressRepositoryProvider.overrideWithValue(
          progress ?? FakeProgressRepository(),
        ),
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 20, 8, 0)),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  await tester.pumpAndSettle();
  return r;
}

void main() {
  group('TopicListScreen — % hoàn thành (P7a-3)', () {
    testWidgets('1/10 từ thuần thục → "10% hoàn thành"', (tester) async {
      await pumpGrid(
        tester,
        progress: FakeProgressRepository(progressByWord: {'w1': _progress('w1')}),
      );
      expect(find.text('10% hoàn thành'), findsOneWidget);
      expect(find.text('0% hoàn thành'), findsNothing);
    });

    testWidgets('hai chủ đề độc lập', (tester) async {
      final topics = FakeTopicRepository(
        topics: [
          makeTopic(id: 'family', totalWords: 10),
          makeTopic(id: 'travel', nameVi: 'Du lịch', totalWords: 10, order: 2),
        ],
      );
      final vocab = FakeVocabularyRepository(
        vocabularies: [
          for (var i = 1; i <= 10; i++)
            makeVocabulary(id: 'w$i', word: 'word$i'),
          for (var i = 1; i <= 10; i++)
            makeVocabulary(id: 't$i', word: 'travel$i', topicId: 'travel'),
        ],
      );
      final progressMap = {
        for (var i = 1; i <= 3; i++) 'w$i': _progress('w$i'),
      };
      await pumpGrid(
        tester,
        topics: topics,
        vocab: vocab,
        progress: FakeProgressRepository(progressByWord: progressMap),
      );

      expect(find.text('30% hoàn thành'), findsOneWidget);
      expect(find.text('0% hoàn thành'), findsOneWidget);
    });

    testWidgets('tiến độ mồ côi không làm tăng %', (tester) async {
      final progress = FakeProgressRepository(
        progressByWord: {
          'ghost': WordProgress(
            wordId: 'ghost',
            topicId: 'family',
            stability: 16,
            difficulty: 5.0,
            nextReviewDate: DateTime.utc(2026, 11, 30),
            lastReviewDate: DateTime.utc(2026, 11, 20),
            totalReviews: 3,
            correctReviews: 3,
            state: 'review',
            lastRating: 3,
            pronunciationBestScore: 0,
            isWeak: false,
          ),
        },
      );
      await pumpGrid(tester, progress: progress);
      expect(find.text('0% hoàn thành'), findsOneWidget);
      expect(find.text('10% hoàn thành'), findsNothing);
    });

    testWidgets('lỗi đọc tiến độ → ẩn % + thanh tiến độ, hiện thông báo nhẹ', (tester) async {
      await pumpGrid(
        tester,
        progress: FakeProgressRepository(errorToThrow: Exception('boom')),
      );
      expect(find.text('Chưa thể tải tiến độ học.'), findsOneWidget);
      expect(find.textContaining('% hoàn thành'), findsNothing);
      expect(find.byType(AppProgressBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lỗi OfflineDataUnavailableException từ fetchAllActive → ẩn % + banner', (tester) async {
      final vocab = FakeVocabularyRepository(
        errorToThrow: const OfflineDataUnavailableException(),
        vocabularies: _tenWords(),
      );
      await pumpGrid(tester, vocab: vocab);
      expect(find.text('Chưa thể tải tiến độ học.'), findsOneWidget);
      expect(find.textContaining('% hoàn thành'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('không overflow ở 360×640 + textScale 1.3', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final topics = FakeTopicRepository(
        topics: [
          makeTopic(totalWords: 10, nameVi: 'Đồ ăn & thức uống'),
        ],
      );
      await pumpGrid(
        tester,
        topics: topics,
        progress: FakeProgressRepository(progressByWord: {
          for (var i = 1; i <= 10; i++) 'w$i': _progress('w$i'),
        }),
      );
      expect(find.text('100% hoàn thành'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cùng dữ liệu cho cùng % ở L13 và ở lưới', (tester) async {
      final router = await pumpGrid(
        tester,
        progress: FakeProgressRepository(progressByWord: {'w1': _progress('w1')}),
      );
      expect(find.text('10% hoàn thành'), findsOneWidget);

      router.push('/topics/family');
      await tester.pumpAndSettle();
      expect(find.text('Đã thuần thục 1/10 từ'), findsOneWidget);
      expect(find.text('10% hoàn thành'), findsOneWidget);
    });
  });
}
