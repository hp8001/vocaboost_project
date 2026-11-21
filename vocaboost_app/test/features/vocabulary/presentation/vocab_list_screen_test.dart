import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/widgets/app_chip.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/vocab_list_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress _progress({
  required String wordId,
  required String state,
  required double stability,
  int totalReviews = 3,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: stability,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 11, 30),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: totalReviews,
      correctReviews: totalReviews,
      state: state,
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

Future<GoRouter> pumpList(
  WidgetTester tester, {
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  GoRouter? router,
}) async {
  final r = router ??
      GoRouter(
        initialLocation: '/topics/family',
        routes: [
          GoRoute(
            path: '/topics',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('TOPICS_ROOT'))),
          ),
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
          FakeTopicRepository(
            topics: [makeTopic(nameVi: 'Gia đình', totalWords: 4)],
          ),
        ),
        vocabularyRepositoryProvider.overrideWithValue(
          vocab ??
              FakeVocabularyRepository(
                vocabularies: [
                  makeVocabulary(id: 'w1', word: 'mother'),
                  makeVocabulary(id: 'w2', word: 'father'),
                  makeVocabulary(id: 'w3', word: 'brother'),
                  makeVocabulary(id: 'w4', word: 'sister'),
                ],
              ),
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
  group('VocabListScreen — nối tiến độ (L13)', () {
    testWidgets('chip trạng thái từng từ theo word_progress', (tester) async {
      await pumpList(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {
            'w2': _progress(wordId: 'w2', state: 'learning', stability: 0.5),
            'w3': _progress(wordId: 'w3', state: 'review', stability: 3),
            'w4': _progress(
              wordId: 'w4',
              state: 'review',
              stability: 16,
              totalReviews: 3,
            ),
          },
        ),
      );

      // Mỗi nhãn xuất hiện 2 lần: 1 ở hàng chip lọc + 1 ở chip từng từ.
      expect(find.text('Mới'), findsNWidgets(2));
      expect(find.text('Đang học'), findsNWidgets(2));
      expect(find.text('Ôn lại'), findsNWidgets(2));
      expect(find.text('Thuần thục'), findsNWidgets(2));
    });

    testWidgets('thẻ tóm tắt: "Đã thuần thục x/N từ — y% hoàn thành"', (tester) async {
      await pumpList(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {
            'w1': _progress(
              wordId: 'w1',
              state: 'review',
              stability: 16,
              totalReviews: 3,
            ),
          },
        ),
      );

      expect(find.text('Đã thuần thục 1/4 từ'), findsOneWidget);
      expect(find.text('25% hoàn thành'), findsOneWidget);
    });

    testWidgets('chip lọc lọc đúng danh sách', (tester) async {
      await pumpList(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {
            'w1': _progress(
              wordId: 'w1',
              state: 'review',
              stability: 16,
              totalReviews: 3,
            ),
            'w2': _progress(wordId: 'w2', state: 'learning', stability: 0.5),
            'w3': _progress(wordId: 'w3', state: 'review', stability: 3),
          },
        ),
      );

      expect(find.text('mother'), findsOneWidget);
      expect(find.text('father'), findsOneWidget);
      expect(find.text('brother'), findsOneWidget);
      expect(find.text('sister'), findsOneWidget);

      await tester.tap(find.widgetWithText(AppChip, 'Mới'));
      await tester.pumpAndSettle();
      expect(find.text('mother'), findsNothing);
      expect(find.text('father'), findsNothing);
      expect(find.text('brother'), findsNothing);
      expect(find.text('sister'), findsOneWidget);

      await tester.tap(find.widgetWithText(AppChip, 'Đang học'));
      await tester.pumpAndSettle();
      expect(find.text('father'), findsOneWidget);

      await tester.tap(find.widgetWithText(AppChip, 'Ôn lại'));
      await tester.pumpAndSettle();
      expect(find.text('brother'), findsOneWidget);

      await tester.tap(find.widgetWithText(AppChip, 'Thuần thục'));
      await tester.pumpAndSettle();
      expect(find.text('mother'), findsOneWidget);
    });

    testWidgets('lỗi đọc tiến độ: không crash, từ hiện Mới, ẩn thẻ tóm tắt', (tester) async {
      await pumpList(
        tester,
        progress: FakeProgressRepository(errorToThrow: Exception('boom')),
      );

      expect(find.text('mother'), findsOneWidget);
      expect(find.text('Chưa thể tải tiến độ học.'), findsOneWidget);
      expect(find.textContaining('Đã thuần thục'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Back khi mở thẳng /topics/family → go /topics', (tester) async {
      final router = GoRouter(
        initialLocation: '/topics/family',
        routes: [
          GoRoute(
            path: '/topics',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('TOPICS_ROOT'))),
          ),
          GoRoute(
            path: '/topics/:topicId',
            builder: (_, _) => const VocabListScreen(topicId: 'family'),
          ),
        ],
      );
      await pumpList(tester, router: router);
      expect(router.state.matchedLocation, '/topics/family');

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');
    });
  });
}
