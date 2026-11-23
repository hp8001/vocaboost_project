import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/flashcard_screen.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/review_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/topic_list_screen.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/vocab_list_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

final t0 = DateTime.utc(2026, 11, 20, 8, 0);

WordProgress _mastered(String wordId) => WordProgress(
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

WordProgress _dueNotMastered(String wordId) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 2,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

List<Vocabulary> _tenWords() =>
    [for (var i = 1; i <= 10; i++) makeVocabulary(id: 'w$i', word: 'word$i')];

Future<void> pumpApp(
  WidgetTester tester, {
  required GoRouter router,
  required FakeVocabularyRepository vocab,
  required FakeProgressRepository progress,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(topics: [makeTopic(totalWords: 10)]),
        ),
        vocabularyRepositoryProvider.overrideWithValue(vocab),
        progressRepositoryProvider.overrideWithValue(progress),
        studySessionSinkProvider.overrideWithValue(FakeStudySessionSink()),
        nowProvider.overrideWithValue(() => t0),
        ttsServiceProvider.overrideWithValue(FakeTtsService()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> learnAll(WidgetTester tester) async {
  for (var i = 1; i <= 10; i++) {
    await tester.tap(find.text('word$i'));
    await tester.pump();
    await tester.tap(find.text('Dễ'));
    await tester.pump();
  }
}

void main() {
  group('Làm mới topicMasteryProvider khi rời màn học (P7a-3)', () {
    testWidgets('ngăn xếp /topics → /review; ôn xong bằng Xong → lưới 10% và fetchAllCalls tăng', (tester) async {
      final progress = FakeProgressRepository(
        progressByWord: {'w1': _dueNotMastered('w1')},
      );
      final vocab = FakeVocabularyRepository(
        vocabularies: [makeVocabulary(id: 'w1', word: 'mother')],
      );
      final router = GoRouter(
        initialLocation: '/topics',
        routes: [
          GoRoute(path: '/topics', builder: (_, _) => const TopicListScreen()),
          GoRoute(path: '/review', builder: (_, _) => const ReviewScreen()),
        ],
      );
      await pumpApp(tester, router: router, vocab: vocab, progress: progress);
      expect(find.text('0% hoàn thành'), findsOneWidget);
      expect(progress.fetchAllCalls, 1);

      await tester.tap(find.text('Ôn tập'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/review');

      await tester.tap(find.text('mother'));
      await tester.pump();
      await tester.tap(find.text('Tốt'));
      await tester.pump();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      expect(find.text('Hoàn thành phiên học'), findsOneWidget);

      progress.progressByWord = {'w1': _mastered('w1')};

      await tester.tap(find.text('Xong'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');
      expect(find.text('10% hoàn thành'), findsOneWidget);
      expect(progress.fetchAllCalls, greaterThanOrEqualTo(2));
    });

    testWidgets('/topics → /learn/:topicId; học hết từ mới, Xong → lưới 10% và fetchAllCalls tăng', (tester) async {
      final progress = FakeProgressRepository();
      final vocab = FakeVocabularyRepository(vocabularies: _tenWords());
      final router = GoRouter(
        initialLocation: '/topics',
        routes: [
          GoRoute(path: '/topics', builder: (_, _) => const TopicListScreen()),
          GoRoute(
            path: '/learn/:topicId',
            builder: (context, state) =>
                FlashcardScreen(topicId: state.pathParameters['topicId']!),
          ),
        ],
      );
      await pumpApp(tester, router: router, vocab: vocab, progress: progress);
      expect(progress.fetchAllCalls, 1);

      router.push('/learn/family');
      await tester.pumpAndSettle();
      await learnAll(tester);
      expect(find.text('Hoàn thành phiên học'), findsOneWidget);

      progress.progressByWord = {'w1': _mastered('w1')};

      await tester.tap(find.text('Xong'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');
      expect(find.text('10% hoàn thành'), findsOneWidget);
      expect(progress.fetchAllCalls, greaterThanOrEqualTo(2));
    });

    testWidgets('/topics → /learn/:topicId; rời bằng Back hệ thống → fetchAllCalls tăng', (tester) async {
      final progress = FakeProgressRepository();
      final vocab = FakeVocabularyRepository(vocabularies: _tenWords());
      final router = GoRouter(
        initialLocation: '/topics',
        routes: [
          GoRoute(path: '/topics', builder: (_, _) => const TopicListScreen()),
          GoRoute(
            path: '/learn/:topicId',
            builder: (context, state) =>
                FlashcardScreen(topicId: state.pathParameters['topicId']!),
          ),
        ],
      );
      await pumpApp(tester, router: router, vocab: vocab, progress: progress);
      expect(progress.fetchAllCalls, 1);

      router.push('/learn/family');
      await tester.pumpAndSettle();
      await tester.tap(find.text('word1'));
      await tester.pump();
      await tester.tap(find.text('Dễ'));
      await tester.pump();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/topics');
      expect(progress.fetchAllCalls, greaterThanOrEqualTo(2));
    });

    testWidgets('đường thật: /topics → L13 → /learn; Xong về L13 → Back về lưới: 10% + fetchAllCalls tăng', (tester) async {
      final progress = FakeProgressRepository();
      final vocab = FakeVocabularyRepository(vocabularies: _tenWords());
      final router = GoRouter(
        initialLocation: '/topics',
        routes: [
          GoRoute(path: '/topics', builder: (_, _) => const TopicListScreen()),
          GoRoute(
            path: '/topics/:topicId',
            builder: (_, _) => const VocabListScreen(topicId: 'family'),
          ),
          GoRoute(
            path: '/learn/:topicId',
            builder: (context, state) =>
                FlashcardScreen(topicId: state.pathParameters['topicId']!),
          ),
        ],
      );
      await pumpApp(tester, router: router, vocab: vocab, progress: progress);
      expect(find.text('0% hoàn thành'), findsOneWidget);
      expect(progress.fetchAllCalls, 1);

      router.push('/topics/family');
      await tester.pumpAndSettle();
      expect(find.text('Đã thuần thục 0/10 từ'), findsOneWidget);

      router.push('/learn/family');
      await tester.pumpAndSettle();
      await learnAll(tester);
      expect(find.text('Hoàn thành phiên học'), findsOneWidget);

      progress.progressByWord = {'w1': _mastered('w1')};

      await tester.tap(find.text('Xong'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics/family');
      expect(find.text('Đã thuần thục 1/10 từ'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');
      expect(find.text('10% hoàn thành'), findsOneWidget);
      expect(progress.fetchAllCalls, greaterThanOrEqualTo(2));
    });
  });
}
