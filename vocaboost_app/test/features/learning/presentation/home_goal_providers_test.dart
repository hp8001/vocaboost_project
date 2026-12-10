import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/home_goal_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/home_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/statistics/domain/study_forecast.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/statistics/presentation/providers/stats_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_reader.dart';
import '../../../helpers/fake_today_learned_reader.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

final defaultGoalNow = DateTime.utc(2026, 11, 20, 8, 0);

WordProgress _progress(String wordId, [String topicId = 'family']) => WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3,
      difficulty: 5,
      nextReviewDate: DateTime.utc(2026, 12, 1),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: 1,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

ProviderContainer makeHomeGoalContainer({
  FakeTodayLearnedReader? todayLearned,
  FakeStudySessionReader? reader,
  FakeProgressRepository? progress,
  FakeVocabularyRepository? vocab,
  FakeTopicRepository? topics,
  DateTime Function()? now,
}) {
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith((ref) => Stream.value('u1')),
      todayLearnedReaderProvider.overrideWithValue(
        todayLearned ?? FakeTodayLearnedReader(),
      ),
      studySessionReaderProvider.overrideWithValue(
        reader ??
            FakeStudySessionReader(
              firstSessionDate: DateTime.utc(2026, 11, 1),
            ),
      ),
      progressRepositoryProvider.overrideWithValue(progress ?? FakeProgressRepository()),
      vocabularyRepositoryProvider.overrideWithValue(vocab ?? FakeVocabularyRepository()),
      topicRepositoryProvider.overrideWithValue(topics ?? FakeTopicRepository()),
      nowProvider.overrideWithValue(now ?? () => defaultGoalNow),
    ],
  );
  addTearDown(container.dispose);
  final listenerToday = container.listen(homeTodayLearnedProvider, (_, _) {});
  addTearDown(listenerToday.close);
  final listenerForecast = container.listen(homeForecastProvider, (_, _) {});
  addTearDown(listenerForecast.close);
  return container;
}

void main() {
  group('homeTodayLearnedProvider', () {
    test('đọc đúng 1 lần và trả số từ đã học', () async {
      final reader = FakeTodayLearnedReader(learned: 5);
      final container = makeHomeGoalContainer(todayLearned: reader);
      final result = await container.read(homeTodayLearnedProvider.future);
      expect(result.hasError, isFalse);
      expect(result.value, 5);
      expect(reader.learnedTodayCalls, 1);
      expect(reader.lastUid, 'u1');
    });

    test('cộng đúng tổng từ reader', () async {
      final container = makeHomeGoalContainer(
        todayLearned: FakeTodayLearnedReader(learned: 12),
      );
      final result = await container.read(homeTodayLearnedProvider.future);
      expect(result.value, 12);
    });

    test('dùng now từ nowProvider (UTC)', () async {
      final reader = FakeTodayLearnedReader();
      final container = makeHomeGoalContainer(
        todayLearned: reader,
        now: () => DateTime.utc(2026, 11, 20, 9, 30),
      );
      await container.read(homeTodayLearnedProvider.future);
      expect(reader.lastNow, DateTime.utc(2026, 11, 20, 9, 30));
    });

    test('lỗi đọc → hasError = true', () async {
      final container = makeHomeGoalContainer(
        todayLearned: FakeTodayLearnedReader(errorToThrow: Exception('boom')),
      );
      final result = await container.read(homeTodayLearnedProvider.future);
      expect(result.hasError, isTrue);
    });

    test('uid null → value 0, không lỗi', () async {
      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          todayLearnedReaderProvider.overrideWithValue(FakeTodayLearnedReader()),
        ],
      );
      addTearDown(container.dispose);
      final listener = container.listen(homeTodayLearnedProvider, (_, _) {});
      addTearDown(listener.close);
      final result = await container.read(homeTodayLearnedProvider.future);
      expect(result.value, 0);
      expect(result.hasError, isFalse);
    });
  });

  group('homeForecastProvider', () {
    test('firstStudyDate null → NotEnoughData', () async {
      final container = makeHomeGoalContainer(
        reader: FakeStudySessionReader(firstSessionDate: null),
        progress: FakeProgressRepository(
          progressByWord: {'w1': _progress('w1')},
        ),
        vocab: FakeVocabularyRepository(
          vocabularies: [makeVocabulary(id: 'w1')],
        ),
        topics: FakeTopicRepository(topics: [makeTopic()]),
      );
      final result = await container.read(homeForecastProvider.future);
      expect(result.hasError, isFalse);
      expect(result.forecast, isA<NotEnoughData>());
    });

    test('learned = 0 (kể cả có firstStudyDate) → NotEnoughData', () async {
      final container = makeHomeGoalContainer(
        reader: FakeStudySessionReader(
          firstSessionDate: DateTime.utc(2026, 11, 1),
        ),
        progress: FakeProgressRepository(),
        vocab: FakeVocabularyRepository(
          vocabularies: [makeVocabulary(id: 'w1')],
        ),
        topics: FakeTopicRepository(topics: [makeTopic()]),
      );
      final result = await container.read(homeForecastProvider.future);
      expect(result.forecast, isA<NotEnoughData>());
    });

    test('học hết mục tiêu → Completed', () async {
      final container = makeHomeGoalContainer(
        reader: FakeStudySessionReader(
          firstSessionDate: DateTime.utc(2026, 11, 1),
        ),
        progress: FakeProgressRepository(
          progressByWord: {'w1': _progress('w1')},
        ),
        vocab: FakeVocabularyRepository(
          vocabularies: [makeVocabulary(id: 'w1')],
        ),
        topics: FakeTopicRepository(topics: [makeTopic()]),
      );
      final result = await container.read(homeForecastProvider.future);
      expect(result.hasError, isFalse);
      expect(result.forecast, isA<Completed>());
      expect(result.targetWords, 1);
      expect(result.learnedWords, 1);
    });

    test('còn từ → Estimate với số từ còn lại', () async {
      final progress = <String, WordProgress>{};
      for (var i = 1; i <= 3; i++) {
        progress['w$i'] = _progress('w$i');
      }
      final vocab = <Vocabulary>[];
      for (var i = 1; i <= 5; i++) {
        vocab.add(makeVocabulary(id: 'w$i'));
      }
      final container = makeHomeGoalContainer(
        reader: FakeStudySessionReader(
          firstSessionDate: DateTime.utc(2026, 11, 10),
        ),
        progress: FakeProgressRepository(progressByWord: progress),
        vocab: FakeVocabularyRepository(vocabularies: vocab),
        topics: FakeTopicRepository(topics: [makeTopic(totalWords: 5)]),
      );
      final result = await container.read(homeForecastProvider.future);
      expect(result.forecast, isA<Estimate>());
      final estimate = result.forecast as Estimate;
      expect(estimate.remainingWords, 2);
      expect(estimate.isFarFuture, isFalse);
    });

    test('còn rất nhiều → isFarFuture = true', () async {
      final progress = <String, WordProgress>{'w1': _progress('w1')};
      final vocab = <Vocabulary>[];
      for (var i = 1; i <= 100; i++) {
        vocab.add(makeVocabulary(id: 'w$i'));
      }
      final container = makeHomeGoalContainer(
        reader: FakeStudySessionReader(
          firstSessionDate: DateTime.utc(2026, 11, 1),
        ),
        progress: FakeProgressRepository(progressByWord: progress),
        vocab: FakeVocabularyRepository(vocabularies: vocab),
        topics: FakeTopicRepository(topics: [makeTopic(totalWords: 100)]),
      );
      final result = await container.read(homeForecastProvider.future);
      final estimate = result.forecast as Estimate;
      expect(estimate.isFarFuture, isTrue);
    });

    test('lỗi đọc firstStudyDate → hasError = true', () async {
      final container = makeHomeGoalContainer(
        reader: FakeStudySessionReader(errorToThrow: Exception('boom')),
      );
      final result = await container.read(homeForecastProvider.future);
      expect(result.hasError, isTrue);
    });

    test('homeOverviewProvider lỗi → forecast hasError = true', () async {
      final container = makeHomeGoalContainer(
        progress: FakeProgressRepository(errorToThrow: Exception('overview boom')),
      );
      final overview = await container.read(homeOverviewProvider.future);
      expect(overview.hasError, isTrue);
      final result = await container.read(homeForecastProvider.future);
      expect(result.hasError, isTrue);
    });
  });
}
