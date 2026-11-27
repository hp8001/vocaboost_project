import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress storedProgress(String wordId) => WordProgress(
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
      pronunciationBestScore: 90.0,
      isWeak: false,
      lastPronunciationConfidence: null,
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
        progressRepositoryProvider.overrideWithValue(progressRepo),
        studySessionSinkProvider.overrideWithValue(sink),
        nowProvider.overrideWithValue(() => t0),
      ],
    );
  }

  Future<LearningState> waitForStateOn(
    ProviderContainer c, {
    String topicId = 'family',
    bool Function(LearningState)? predicate,
  }) async {
    final pred = predicate ?? (s) => s is! LearningLoading;
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = c.read(learningControllerProvider(topicId)).value;
      if (state != null && pred(state)) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ trạng thái quá lâu.');
  }

  Future<LearningState> initSession() async {
    final sub = container.listen(
      learningControllerProvider('family'),
      (_, _) {},
    );
    addTearDown(sub.close);
    return waitForStateOn(container);
  }

  void flip() =>
      container.read(learningControllerProvider('family').notifier).flipCard();

  void rate(int rating) =>
      container.read(learningControllerProvider('family').notifier).rate(rating);

  void exitEarly() =>
      container.read(learningControllerProvider('family').notifier).exitEarly();

  LearningActive activeOrFail(LearningState state) {
    expect(state, isA<LearningActive>());
    return state as LearningActive;
  }

  group('LearningController.isTopicCompleted — helper thuần', () {
    test('activeIds rỗng → false (không thể hoàn thành chủ đề rỗng)', () {
      expect(
        LearningController.isTopicCompleted(
          activeIds: {},
          progressedBeforeIds: {},
          ratedIds: {},
        ),
        isFalse,
      );
    });

    test('phủ hết khi rated + progressedBefore phủ toàn bộ active', () {
      expect(
        LearningController.isTopicCompleted(
          activeIds: {'w1', 'w2'},
          progressedBeforeIds: {},
          ratedIds: {'w1', 'w2'},
        ),
        isTrue,
      );
    });

    test('thoát sớm vừa đủ phủ hết → true', () {
      expect(
        LearningController.isTopicCompleted(
          activeIds: {'w1', 'w2'},
          progressedBeforeIds: {'w1'},
          ratedIds: {'w2'},
        ),
        isTrue,
      );
    });

    test('còn từ chưa phủ → false', () {
      expect(
        LearningController.isTopicCompleted(
          activeIds: {'w1', 'w2'},
          progressedBeforeIds: {'w1'},
          ratedIds: {},
        ),
        isFalse,
      );
      expect(
        LearningController.isTopicCompleted(
          activeIds: {'w1', 'w2'},
          progressedBeforeIds: {},
          ratedIds: {'w1'},
        ),
        isFalse,
      );
    });

    test('tiến độ mồ côi không tính vào việc phủ', () {
      expect(
        LearningController.isTopicCompleted(
          activeIds: {'w1', 'w2'},
          progressedBeforeIds: {'w99'},
          ratedIds: {},
        ),
        isFalse,
      );
      expect(
        LearningController.isTopicCompleted(
          activeIds: {'w1', 'w2'},
          progressedBeforeIds: {'w99', 'w1', 'w2'},
          ratedIds: {},
        ),
        isTrue,
      );
    });
  });

  group('Learn topicId/topicCompleted — hành vi controller', () {
    test('topicId luôn = chủ đề đang học (hoàn thành)', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(1);
      flip();
      rate(3);
      await Future<void>.delayed(Duration.zero);

      final done =
          container.read(learningControllerProvider('family')).value! as LearningCompleted;
      expect(done.summary.topicId, 'family');
      expect(done.summary.topicCompleted, isTrue);
    });

    test('topicId luôn = chủ đề đang học (thoát sớm)', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(3);
      exitEarly();

      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.topicId, 'family');
      expect(sink.accepted.single.topicCompleted, isFalse);
    });

    test('hoàn thành khi học nốt từ chưa học cuối cùng → topicCompleted true', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(1);
      flip();
      rate(3);
      await Future<void>.delayed(Duration.zero);

      final done =
          container.read(learningControllerProvider('family')).value! as LearningCompleted;
      expect(done.summary.topicCompleted, isTrue);
    });

    test('còn từ chưa học → topicCompleted false (thoát sớm)', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(3);
      exitEarly();

      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.topicCompleted, isFalse);
    });

    test('tiến độ mồ côi không làm cờ sai (hoàn thành vẫn true)', () async {
      container = makeContainer(progress: {'w99': storedProgress('w99')});
      addTearDown(container.dispose);
      await initSession();

      final s =
          activeOrFail(container.read(learningControllerProvider('family')).value!);
      expect(s.queue.map((v) => v.id), ['w1', 'w2']);

      flip();
      rate(3);
      flip();
      rate(3);
      await Future<void>.delayed(Duration.zero);

      final done =
          container.read(learningControllerProvider('family')).value! as LearningCompleted;
      expect(done.summary.topicCompleted, isTrue);
    });

    test('chỉ có tiến độ mồ côi → không phủ (thoát sớm → false)', () async {
      container = makeContainer(progress: {'w99': storedProgress('w99')});
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(3);
      exitEarly();

      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.topicCompleted, isFalse);
    });
  });
}
