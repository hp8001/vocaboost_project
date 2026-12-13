import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/learning_constants.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress_mapper.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/review_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress makeProgress({
  String wordId = 'w1',
  String topicId = 'family',
  DateTime? nextReviewDate,
  String state = 'review',
}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: nextReviewDate ?? DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 2,
      correctReviews: 1,
      state: state,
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

  ProviderContainer makeContainer({
    List<Vocabulary>? vocabularies,
    Map<String, WordProgress>? progress,
    StreamController<String?>? uidController,
  }) {
    vocabRepo = FakeVocabularyRepository(
      vocabularies: vocabularies ??
          [
            makeVocabulary(id: 'w1', word: 'mother'),
            makeVocabulary(id: 'w2', word: 'father'),
          ],
    );
    progressRepo = FakeProgressRepository(progressByWord: progress ?? {});
    sink = FakeStudySessionSink();
    return ProviderContainer(
      overrides: [
        if (uidController != null)
          authStateProvider.overrideWith((ref) => uidController.stream)
        else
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

  void flip() =>
      container.read(reviewControllerProvider.notifier).flipCard();
  void rate(int r) =>
      container.read(reviewControllerProvider.notifier).rate(r);
  void next() =>
      container.read(reviewControllerProvider.notifier).continueNext();
  void exitEarly() =>
      container.read(reviewControllerProvider.notifier).exitEarly();

  ReviewActive activeOrFail(ReviewState s) {
    expect(s, isA<ReviewActive>());
    return s as ReviewActive;
  }

  group('Xây dựng hàng đợi', () {
    test('ghép đúng theo nextReviewDate + bỏ mồ côi', () async {
      container = makeContainer(
        progress: {
          'w1': makeProgress(
              wordId: 'w1', nextReviewDate: DateTime.utc(2026, 11, 19)),
          'w2': makeProgress(
              wordId: 'w2', nextReviewDate: DateTime.utc(2026, 11, 18)),
          'orphan': makeProgress(
              wordId: 'orphan', nextReviewDate: DateTime.utc(2026, 11, 19)),
        },
      );
      addTearDown(container.dispose);
      final s = activeOrFail(await initSession());
      expect(s.queue.map((c) => c.vocab.id), ['w2', 'w1']);
      expect(vocabRepo.fetchAllActiveCalls, 1);
    });

    test('cắt reviewSessionLimit = 20', () async {
      final many = <Vocabulary>[];
      final progress = <String, WordProgress>{};
      for (var i = 0; i < 25; i++) {
        final id = 'w$i';
        many.add(makeVocabulary(id: id, word: 'w$i'));
        progress[id] = makeProgress(
          wordId: id,
          nextReviewDate: DateTime.utc(2026, 11, 1).add(Duration(days: i)),
        );
      }
      container = makeContainer(vocabularies: many, progress: progress);
      addTearDown(container.dispose);
      final s = activeOrFail(await initSession());
      expect(s.total, LearningConstants.reviewSessionLimit);
      expect(s.queue.first.vocab.id, 'w0');
    });

    test('rỗng → ReviewEmpty và KHÔNG gọi fetchAllActive', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      final s = await initSession();
      expect(s, isA<ReviewEmpty>());
      expect(vocabRepo.fetchAllActiveCalls, 0);
      expect(progressRepo.fetchDueCalls, 1);
    });

    test('fetchAllActive ném OfflineDataUnavailableException → ReviewError', () async {
      container = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1')},
      );
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();
      addTearDown(container.dispose);
      final s = await initSession();
      expect(s, isA<ReviewError>());
      expect((s as ReviewError).error, isA<OfflineDataUnavailableException>());
    });

    test('fetchDue ném ngoại lệ → ReviewError', () async {
      container = makeContainer();
      progressRepo.errorToThrow = const OfflineDataUnavailableException();
      addTearDown(container.dispose);
      final s = await initSession();
      expect(s, isA<ReviewError>());
    });
  });
  group('rate / Tiếp tục', () {
    test('rate lưu đúng kết quả WordProgressMapper.applyReview', () async {
      container = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1')},
      );
      addTearDown(container.dispose);
      final initial = activeOrFail(await initSession());
      flip();
      rate(3);
      await Future<void>.delayed(Duration.zero);

      expect(progressRepo.saved, hasLength(1));
      expect(
        progressRepo.saved.single,
        WordProgressMapper.applyReview(
          initial.current.progress,
          wordId: 'w1',
          topicId: 'family',
          rating: 3,
          now: t0,
        ),
      );

      final after = activeOrFail(container.read(reviewControllerProvider).value!);
      expect(after.index, 0);
      expect(after.rated, contains('w1'));
      expect(after.ratedProgress, isNotNull);
      expect(after.isFlipped, isTrue);
    });

    test('chống nhấn đúp: mỗi từ chỉ lưu một lần', () async {
      container = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1')},
      );
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(3);
      rate(4);
      await Future<void>.delayed(Duration.zero);
      expect(progressRepo.saved, hasLength(1));
    });

    test('Học lại (1) không xếp lại thẻ; Tiếp tục chuyển sang từ kế tiếp', () async {
      container = makeContainer(
        progress: {
          'w1': makeProgress(
              wordId: 'w1', nextReviewDate: DateTime.utc(2026, 11, 18)),
          'w2': makeProgress(
              wordId: 'w2', nextReviewDate: DateTime.utc(2026, 11, 19)),
        },
      );
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(1);
      final rated = activeOrFail(container.read(reviewControllerProvider).value!);
      expect(rated.queue.map((c) => c.vocab.id), ['w1', 'w2']);
      next();
      final moved = activeOrFail(container.read(reviewControllerProvider).value!);
      expect(moved.index, 1);
      expect(moved.isFlipped, isFalse);
      expect(moved.current.vocab.id, 'w2');
      expect(moved.ratedProgress, isNull);
    });

    test('hoàn thành hết hàng đợi → ReviewCompleted, sink đúng 1 lần sessionType review', () async {
      container = makeContainer(
        progress: {
          'w1': makeProgress(wordId: 'w1'),
          'w2': makeProgress(
              wordId: 'w2', nextReviewDate: DateTime.utc(2026, 11, 19)),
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
      expect(sink.accepted.single.sessionType, SessionType.review);
      expect(sink.accepted.single.wordsStudied, 2);
    });
  });

  group('Sink thoát sớm', () {
    test('≥1 từ đã chấm → sink đúng 1 lần; gọi 2 lần chỉ 1 lần', () async {
      container = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1')},
      );
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(2);
      await Future<void>.delayed(Duration.zero);
      exitEarly();
      exitEarly();
      await Future<void>.delayed(Duration.zero);
      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.sessionType, SessionType.review);
      expect(sink.accepted.single.wordsStudied, 1);
    });

    test('0 từ chấm → không gọi sink', () async {
      container = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1')},
      );
      addTearDown(container.dispose);
      await initSession();
      exitEarly();
      await Future<void>.delayed(Duration.zero);
      expect(sink.accepted, isEmpty);
    });
  });

  group('Handler lỗi lưu không dùng ref/state', () {
    test('lỗi lưu không làm sập; hủy controller khi lưu còn chờ → không crash', () async {
      final c = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1')},
      );
      final sub = c.listen(reviewControllerProvider, (_, _) {});
      addTearDown(sub.close);
      addTearDown(c.dispose);
      await waitForStateOn(c, predicate: (s) => s is ReviewActive);
      c.read(reviewControllerProvider.notifier).flipCard();

      progressRepo.saveGate = Completer<void>();
      c.read(reviewControllerProvider.notifier).rate(3);
      expect(progressRepo.saveStarted, isTrue);

      sub.close();
      c.dispose();

      progressRepo.saveErrorToThrow = Exception('boom');
      progressRepo.saveGate!.complete();
      await Future<void>.delayed(Duration.zero);
    });
  });

  group('authStateProvider', () {
    test('phát lại cùng uid không rebuild / không mất phiên', () async {
      final uidController = StreamController<String?>.broadcast(sync: true);
      addTearDown(uidController.close);
      container = makeContainer(
        progress: {'w1': makeProgress(wordId: 'w1')},
        uidController: uidController,
      );
      addTearDown(container.dispose);
      final sub = container.listen(reviewControllerProvider, (_, _) {});
      addTearDown(sub.close);

      uidController.add('u1');
      final s = await waitForStateOn(container, predicate: (s) => s is ReviewActive);
      expect(s, isA<ReviewActive>());
      expect(progressRepo.fetchDueCalls, 1);

      uidController.add('u1');
      await Future<void>.delayed(Duration.zero);
      expect(progressRepo.fetchDueCalls, 1);
      expect(container.read(reviewControllerProvider).value, isA<ReviewActive>());
    });

    test('chưa đăng nhập → ReviewError; auth loading → ReviewLoading', () async {
      final uidController = StreamController<String?>.broadcast(sync: true);
      addTearDown(uidController.close);
      container = makeContainer(uidController: uidController);
      addTearDown(container.dispose);
      final sub = container.listen(reviewControllerProvider, (_, _) {});
      addTearDown(sub.close);

      final loading = await waitForStateOn(container,
          predicate: (s) => s is ReviewLoading);
      expect(loading, isA<ReviewLoading>());

      uidController.add(null);
      final s = await waitForStateOn(container);
      expect(s, isA<ReviewError>());
      expect((s as ReviewError).error, isA<StateError>());
    });
  });
}
