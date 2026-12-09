import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/utils/date_utils.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/statistics/domain/study_forecast.dart';
import 'package:vocaboost_app/features/statistics/presentation/providers/stats_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_reader.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

final defaultStatsNow = DateTime.utc(2026, 11, 20, 8, 0);

WordProgress makeProgress({
  required String wordId,
  String topicId = 'family',
  int totalReviews = 1,
  int correctReviews = 1,
  double pronunciationBestScore = 0,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3,
      difficulty: 5,
      nextReviewDate: DateTime.utc(2026, 12, 1),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: totalReviews,
      correctReviews: correctReviews,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: pronunciationBestScore,
      isWeak: false,
    );

ProviderContainer makeStatsContainer({
  FakeStudySessionReader? reader,
  FakeProgressRepository? progress,
  FakeVocabularyRepository? vocab,
  FakeTopicRepository? topics,
  DateTime Function()? now,
}) {
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith((ref) => Stream.value('u1')),
      studySessionReaderProvider.overrideWithValue(
        reader ??
            FakeStudySessionReader(firstSessionDate: DateTime.utc(2026, 11, 1)),
      ),
      progressRepositoryProvider.overrideWithValue(progress ?? FakeProgressRepository()),
      vocabularyRepositoryProvider.overrideWithValue(vocab ?? FakeVocabularyRepository()),
      topicRepositoryProvider.overrideWithValue(topics ?? FakeTopicRepository()),
      nowProvider.overrideWithValue(now ?? () => defaultStatsNow),
    ],
  );
  addTearDown(container.dispose);
  // Giữ listener để autoDispose provider không bị dispose giữa chừng khi chỉ
  // dùng read(.future) — nếu không, future có thể không bao giờ hoàn tất.
  final listener = container.listen(statsOverviewProvider, (_, _) {});
  addTearDown(listener.close);
  return container;
}

void main() {
  group('statsOverviewProvider', () {
    test('đủ dữ liệu: targetWords/learned/dayCounts/accuracy/forecast', () async {
      final reader = FakeStudySessionReader(
        sessions: [
          makeStudySession(DateTime.utc(2026, 11, 20, 2, 0), type: 'learn'),
          makeStudySession(DateTime.utc(2026, 11, 20, 3, 0), type: 'review'),
        ],
        firstSessionDate: DateTime.utc(2026, 11, 1),
      );
      final progress = FakeProgressRepository(progressByWord: {
        'w1': makeProgress(wordId: 'w1', totalReviews: 2, correctReviews: 1),
        'w2': makeProgress(
          wordId: 'w2',
          topicId: 'travel',
          totalReviews: 3,
          correctReviews: 3,
        ),
      });
      final vocab = FakeVocabularyRepository(vocabularies: [
        makeVocabulary(id: 'w1', topicId: 'family'),
        makeVocabulary(id: 'w2', topicId: 'travel'),
      ]);
      final topics = FakeTopicRepository(topics: [
        makeTopic(id: 'family'),
        makeTopic(id: 'travel'),
      ]);

      final container = makeStatsContainer(
        reader: reader,
        progress: progress,
        vocab: vocab,
        topics: topics,
      );
      final overview = await container.read(statsOverviewProvider.future);

      expect(overview.hasError, isFalse);
      expect(overview.isEmpty, isFalse);
      expect(overview.targetWords, 2);
      expect(overview.learned, 2);
      expect(overview.dayCounts7, hasLength(7));
      expect(overview.dayCounts30, hasLength(30));
      expect(overview.dayCounts7.last.learned, 1);
      expect(overview.dayCounts7.last.reviewed, 1);
      expect(overview.topicAccuracy.map((a) => a.topicId), ['family', 'travel']);
      expect(overview.topicAccuracy.first.correctRate, 0.5);
      expect(overview.forecast, isA<Completed>());
    });

    test('empty khi firstSessionDate null và chưa có tiến độ (kể cả có phiên trong 30 ngày)', () async {
      final reader = FakeStudySessionReader(
        sessions: [makeStudySession(DateTime.utc(2026, 11, 20, 2, 0))],
        firstSessionDate: null,
      );
      final container = makeStatsContainer(reader: reader);
      final overview = await container.read(statsOverviewProvider.future);
      expect(overview.isEmpty, isTrue);
    });

    test('phiên cũ hơn 30 ngày → không empty', () async {
      final reader = FakeStudySessionReader(
        sessions: const [],
        firstSessionDate: DateTime.utc(2026, 10, 1),
      );
      final container = makeStatsContainer(reader: reader);
      final overview = await container.read(statsOverviewProvider.future);
      expect(overview.isEmpty, isFalse);
    });

    test('từ active thuộc chủ đề bị ẩn không tính vào targetWords/learned (learned ≤ target)', () async {
      final reader = FakeStudySessionReader(
        firstSessionDate: DateTime.utc(2026, 11, 1),
      );
      final progress = FakeProgressRepository(progressByWord: {
        'w1': makeProgress(wordId: 'w1'),
        'w2': makeProgress(wordId: 'w2', topicId: 'travel'),
      });
      final vocab = FakeVocabularyRepository(vocabularies: [
        makeVocabulary(id: 'w1', topicId: 'family'),
        makeVocabulary(id: 'w2', topicId: 'travel'), // active nhưng topic ẩn
      ]);
      final topics = FakeTopicRepository(topics: [makeTopic(id: 'family')]);

      final container = makeStatsContainer(
        reader: reader,
        progress: progress,
        vocab: vocab,
        topics: topics,
      );
      final overview = await container.read(statsOverviewProvider.future);

      expect(overview.targetWords, 1);
      expect(overview.learned, 1);
      expect(overview.learned <= overview.targetWords, isTrue);
    });

    test('lỗi đọc → hasError', () async {
      final reader = FakeStudySessionReader(errorToThrow: Exception('boom'));
      final container = makeStatsContainer(reader: reader);
      final overview = await container.read(statsOverviewProvider.future);
      expect(overview.hasError, isTrue);
    });

    test('đọc đúng 1 lần với since = đầu ngày VN hôm nay trừ 29 ngày', () async {
      final reader = FakeStudySessionReader(
        firstSessionDate: DateTime.utc(2026, 11, 1),
      );
      final container = makeStatsContainer(reader: reader);
      await container.read(statsOverviewProvider.future);

      expect(reader.fetchSinceCalls, 1);
      expect(reader.fetchFirstSessionDateCalls, 1);
      final expectedSince = startOfVietnamDayUtc(defaultStatsNow)
          .subtract(const Duration(days: 29));
      expect(reader.lastSince, expectedSince);
    });


  });
}
