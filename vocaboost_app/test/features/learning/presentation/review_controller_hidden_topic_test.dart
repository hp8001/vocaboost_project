import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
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
      lastPronunciationConfidence: 0.9,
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

  Future<ReviewState> initSession(ProviderContainer c) async {
    final sub = c.listen(reviewControllerProvider, (_, _) {});
    addTearDown(sub.close);
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = c.read(reviewControllerProvider).value;
      if (state != null && state is! ReviewLoading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ trạng thái quá lâu.');
  }

  group('ReviewController — lọc chủ đề ẩn (P12-3)', () {
    test('từ của chủ đề ẩn KHÔNG xuất hiện trong hàng đợi', () async {
      container = makeContainer(
        progress: {
          'w1': makeProgress(wordId: 'w1', topicId: 'family'),
          'w2': makeProgress(wordId: 'w2', topicId: 'travel'),
        },
        topics: [makeTopic(id: 'family')], // travel ẩn
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<ReviewActive>());
      expect((s as ReviewActive).queue.map((c) => c.vocab.id).toList(),
          ['w1']);
      // Đọc topics active MỚI từ repository mỗi lần mở phiên.
      expect(topicRepo.fetchActiveTopicsCalls, 1);
    });

    test('chủ đề được bật lại thì từ xuất hiện', () async {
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
      final s = await initSession(container);
      expect(s, isA<ReviewActive>());
      expect((s as ReviewActive).queue.map((c) => c.vocab.id).toList(),
          ['w1', 'w2']);
    });

    test('tất cả từ đến hạn thuộc chủ đề ẩn → ReviewEmpty (không lỗi)',
        () async {
      container = makeContainer(
        progress: {
          'w2': makeProgress(wordId: 'w2', topicId: 'travel'),
        },
        topics: [makeTopic(id: 'family')],
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<ReviewEmpty>());
      expect(topicRepo.fetchActiveTopicsCalls, 1);
    });

    test('lỗi đọc chủ đề → ReviewError', () async {
      container = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1', topicId: 'family')},
        topicError: Exception('boom'),
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<ReviewError>());
    });

    test('mở lại phiên đọc topics active mới (tăng qua mỗi lần build)', () async {
      container = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1', topicId: 'family')},
      );
      addTearDown(container.dispose);
      await initSession(container);
      expect(topicRepo.fetchActiveTopicsCalls, 1);

      container.invalidate(reviewControllerProvider);
      await initSession(container);
      expect(topicRepo.fetchActiveTopicsCalls, 2);
    });
  });
}
