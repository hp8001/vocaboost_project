import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/review_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress makeProgress({
  String wordId = 'w1',
  DateTime? nextReviewDate,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: nextReviewDate ?? DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 2,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: false,
      lastPronunciationConfidence: 0.9,
    );

void main() {
  final t0 = DateTime.utc(2026, 11, 20, 8, 0);

  late ProviderContainer container;
  late FakeVocabularyRepository vocabRepo;
  late FakeProgressRepository progressRepo;
  late FakeStudySessionSink sink;

  ProviderContainer makeContainer({Map<String, WordProgress>? progress}) {
    vocabRepo = FakeVocabularyRepository(
      vocabularies: [
        makeVocabulary(id: 'w1', word: 'mother'),
        makeVocabulary(id: 'w2', word: 'father'),
      ],
    );
    progressRepo = FakeProgressRepository(progressByWord: progress ?? {});
    sink = FakeStudySessionSink();
    return ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        vocabularyRepositoryProvider.overrideWithValue(vocabRepo),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(topics: topicsForVocabs(vocabRepo.vocabularies)),
        ),
        progressRepositoryProvider.overrideWithValue(progressRepo),
        studySessionSinkProvider.overrideWithValue(sink),
        nowProvider.overrideWithValue(() => t0),
      ],
    );
  }

  Future<ReviewState> waitForStateOn(
    ProviderContainer c, {
    bool Function(ReviewState)? predicate,
  }) async {
    final pred = predicate ?? (s) => s is! ReviewLoading;
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = c.read(reviewControllerProvider).value;
      if (state != null && pred(state)) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ trạng thái quá lâu.');
  }

  Future<ReviewState> initSession() async {
    final sub = container.listen(reviewControllerProvider, (_, _) {});
    addTearDown(sub.close);
    return waitForStateOn(container);
  }

  void flip() => container.read(reviewControllerProvider.notifier).flipCard();

  void rate(int rating) =>
      container.read(reviewControllerProvider.notifier).rate(rating);

  void next() => container.read(reviewControllerProvider.notifier).continueNext();

  void exitEarly() =>
      container.read(reviewControllerProvider.notifier).exitEarly();

  group('Review session summary — topic fields P8-1b', () {
    test('hoàn thành phiên → topicId null, topicCompleted false, dueCorrectCount 0',
        () async {
      container = makeContainer(
        progress: {
          'w1': makeProgress(wordId: 'w1'),
          'w2': makeProgress(wordId: 'w2'),
        },
      );
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(3);
      next();
      flip();
      rate(4);
      next();

      final s = container.read(reviewControllerProvider).value!;
      expect(s, isA<ReviewCompleted>());
      await Future<void>.delayed(Duration.zero);
      expect(sink.accepted, hasLength(1));

      final summary = sink.accepted.single;
      expect(summary.sessionType, SessionType.review);
      expect(summary.topicId, isNull);
      expect(summary.topicCompleted, isFalse);
      expect(summary.dueCorrectCount, 0);
    });

    test('thoát sớm → topicId null, topicCompleted false', () async {
      container =
          makeContainer(progress: {'w1': makeProgress(wordId: 'w1')});
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(2);
      await Future<void>.delayed(Duration.zero);
      exitEarly();

      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.topicId, isNull);
      expect(sink.accepted.single.topicCompleted, isFalse);
      expect(sink.accepted.single.dueCorrectCount, 0);
    });
  });
}
