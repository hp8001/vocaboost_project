import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/home_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/review_providers.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress makeProgress({
  required String wordId,
  required String topicId,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 2,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: false,
    );

void main() {
  final t0 = DateTime.utc(2026, 11, 20, 8, 0);

  late ProviderContainer container;
  late FakeVocabularyRepository vocabRepo;
  late FakeProgressRepository progressRepo;
  late FakeTopicRepository topicRepo;
  late FakeStudySessionSink sink;

  ProviderContainer makeContainer({
    List<Vocabulary>? vocabularies,
    Map<String, WordProgress>? progress,
    List<Topic>? topics,
    Object? topicError,
  }) {
    final vocabs = vocabularies ??
        [
          makeVocabulary(id: 'w1', word: 'mother'),
          makeVocabulary(id: 'w2', word: 'father', topicId: 'travel'),
        ];
    vocabRepo = FakeVocabularyRepository(vocabularies: vocabs);
    progressRepo = FakeProgressRepository(progressByWord: progress ?? {});
    topicRepo = FakeTopicRepository(
      topics: topics ?? topicsForVocabs(vocabs),
      errorToThrow: topicError,
    );
    sink = FakeStudySessionSink();
    return ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        vocabularyRepositoryProvider.overrideWithValue(vocabRepo),
        progressRepositoryProvider.overrideWithValue(progressRepo),
        topicRepositoryProvider.overrideWithValue(topicRepo),
        studySessionSinkProvider.overrideWithValue(sink),
        nowProvider.overrideWithValue(() => t0),
      ],
    );
  }

  Future<ReviewState> reviewState() async {
    final sub = container.listen(reviewControllerProvider, (_, _) {});
    addTearDown(sub.close);
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = container.read(reviewControllerProvider).value;
      if (state != null && state is! ReviewLoading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ trạng thái review quá lâu.');
  }

  Future<HomeOverview> homeOverview() async {
    final sub = container.listen(homeOverviewProvider, (_, _) {});
    addTearDown(sub.close);
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final value = container.read(homeOverviewProvider).value;
      if (value != null) return value;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ HomeOverview quá lâu.');
  }

  group('HomeOverview — lọc chủ đề ẩn & nhất quán với Ôn tập (P12-3)', () {
    test('dueCount không đếm từ chủ đề ẩn và KHỚP hàng đợi /review', () async {
      container = makeContainer(
        progress: {
          'w1': makeProgress(wordId: 'w1', topicId: 'family'),
          'w2': makeProgress(wordId: 'w2', topicId: 'travel'),
        },
        topics: [makeTopic(id: 'family')], // travel ẩn
      );
      addTearDown(container.dispose);

      final overview = await homeOverview();
      expect(overview.hasError, isFalse);
      expect(overview.dueCount, 1);
      // Home chỉ đọc topics active đúng 1 lần (không đọc thừa).
      expect(topicRepo.fetchActiveTopicsCalls, 1);

      final review = await reviewState();
      expect(review, isA<ReviewActive>());
      expect((review as ReviewActive).queue.length, 1);
      // Ôn tập đọc topics active MỚI (lần đọc thứ 2 trong cùng container).
      expect(topicRepo.fetchActiveTopicsCalls, 2);
    });

    test('chủ đề được bật lại → dueCount tăng và vẫn khớp /review', () async {
      container = makeContainer(
        progress: {
          'w1': makeProgress(wordId: 'w1', topicId: 'family'),
          'w2': makeProgress(wordId: 'w2', topicId: 'travel'),
        },
        topics: topicsForVocabs([
          makeVocabulary(id: 'w1', word: 'mother'),
          makeVocabulary(id: 'w2', word: 'father', topicId: 'travel'),
        ]),
      );
      addTearDown(container.dispose);

      final overview = await homeOverview();
      expect(overview.hasError, isFalse);
      expect(overview.dueCount, 2);

      final review = await reviewState();
      expect(review, isA<ReviewActive>());
      expect((review as ReviewActive).queue.length, 2);
      // Home 1 lần + Ôn tập 1 lần đọc mới.
      expect(topicRepo.fetchActiveTopicsCalls, 2);
    });

    test('lỗi đọc chủ đề → HomeOverview.hasError = true (error + Thử lại)', () async {
      container = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1', topicId: 'family')},
        topicError: Exception('boom'),
      );
      addTearDown(container.dispose);

      final overview = await homeOverview();
      expect(overview.hasError, isTrue);
      expect(overview.dueCount, 0);
    });
  });
}
