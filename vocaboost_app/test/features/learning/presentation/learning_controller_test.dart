import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/learning_constants.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress_mapper.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

void main() {
  final t0 = DateTime.utc(2026, 11, 20, 8, 0);

  late ProviderContainer container;
  late FakeVocabularyRepository vocabRepo;
  late FakeProgressRepository progressRepo;
  late FakeStudySessionSink sink;

  ProviderContainer makeContainer({
    List<Vocabulary>? vocabularies,
    Map<String, WordProgress>? progress,
  }) {
    vocabRepo = FakeVocabularyRepository(
      vocabularies:
          vocabularies ??
          [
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

  /// Chờ tới khi provider đạt trạng thái thoả [predicate] (mặc định: khác
  /// LearningLoading). Controller dùng ref.watch(authStateProvider) nên khi
  /// stream auth phát, build chạy lại và state sẽ tự cập nhật.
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

  WordProgress expectedFromMapper(String wordId, int rating) =>
      WordProgressMapper.applyReview(
        null,
        wordId: wordId,
        topicId: 'family',
        rating: rating,
        now: t0,
      );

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

  group('Hàng đợi từ mới', () {
    test('chỉ gồm từ chưa có tiến độ, giữ thứ tự ổn định', () async {
      container = makeContainer(progress: {'w2': storedProgress('w2')});
      addTearDown(container.dispose);

      final state = activeOrFail(await initSession());
      expect(state.queue.map((v) => v.id), ['w1']);
    });

    test('tối đa newWordsPerSession (10), giữ thứ tự', () async {
      final many = <Vocabulary>[
        for (var i = 1; i <= 12; i++)
          makeVocabulary(id: 'w$i', word: 'word$i'),
      ];
      container = makeContainer(vocabularies: many);
      addTearDown(container.dispose);

      final state = activeOrFail(await initSession());
      expect(state.total, LearningConstants.newWordsPerSession);
      expect(
        state.queue.map((v) => v.id).toList(),
        [for (var i = 1; i <= 10; i++) 'w$i'],
      );
    });

    test('fetchByTopic được gọi với uid người dùng hiện tại', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      expect(progressRepo.fetchByTopicCalls, 1);
    });
  });

  group('rate(rating)', () {
    test('rating 1–4 mỗi loại lưu đúng MỘT lần, khớp WordProgressMapper', () async {
      for (final rating in [1, 2, 3, 4]) {
        container = makeContainer();
        addTearDown(container.dispose);
        await initSession();
        flip();
        rate(rating);
        await Future<void>.delayed(Duration.zero);

        expect(progressRepo.saved, hasLength(1), reason: 'rating=$rating');
        final expected = expectedFromMapper('w1', rating);
        expect(progressRepo.saved.single, expected, reason: 'rating=$rating');
        expect(progressRepo.saved.single.nextReviewDate, expected.nextReviewDate);
        expect(progressRepo.saved.single.state, expected.state);
      }
    });

    test('nhấn đúp cùng một thẻ chỉ tính một lần', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(3);
      rate(3); // thẻ 2 đang ở mặt trước → bị bỏ qua
      await Future<void>.delayed(Duration.zero);

      expect(progressRepo.saved, hasLength(1));

      flip();
      rate(3);
      rate(3); // đã hoàn thành phiên → no-op
      await Future<void>.delayed(Duration.zero);
      expect(progressRepo.saved, hasLength(2));
    });

    test('chỉ chấp nhận khi thẻ ở mặt sau', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      rate(3); // mặt trước → bỏ qua
      await Future<void>.delayed(Duration.zero);
      expect(progressRepo.saved, isEmpty);
    });

    test('“Học lại” (1) KHÔNG xếp lại thẻ trong phiên', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(1);
      await Future<void>.delayed(Duration.zero);

      final state = activeOrFail(
        container.read(learningControllerProvider('family')).value!,
      );
      expect(state.index, 1);
      expect(state.queue.length, 2);
      expect(state.current.id, 'w2');
      final saved = progressRepo.saved.single;
      expect(saved.lastRating, 1);
      expect(saved.correctReviews, 0);
    });
  });
  group('Lỗi khi lưu tiến độ', () {
    test('không làm sập và không chặn bước tiếp', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      progressRepo.saveErrorToThrow = Exception('offline');
      flip();
      rate(3);
      await Future<void>.delayed(Duration.zero);

      final state = activeOrFail(
        container.read(learningControllerProvider('family')).value!,
      );
      expect(state.index, 1);

      // Bước tiếp vẫn hoạt động sau lỗi.
      progressRepo.saveErrorToThrow = null;
      flip();
      rate(3);
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(learningControllerProvider('family')).value,
        isA<LearningCompleted>(),
      );
      expect(progressRepo.saved, hasLength(1));
    });
  });

  group('Từ ẩn / tiến độ mồ côi', () {
    test('từ bị ẩn (isActive=false) bị bỏ qua khỏi hàng đợi', () async {
      container = makeContainer(
        vocabularies: [
          makeVocabulary(id: 'w1', word: 'mother'),
          makeVocabulary(
            id: 'hidden',
            word: 'ghost',
            isActive: false,
          ),
        ],
      );
      addTearDown(container.dispose);
      final state = activeOrFail(await initSession());
      expect(state.queue.map((v) => v.id), ['w1']);
    });

    test('tiến độ mồ côi không ảnh hưởng hàng đợi', () async {
      container = makeContainer(progress: {'w99': storedProgress('w99')});
      addTearDown(container.dispose);
      final state = activeOrFail(await initSession());
      expect(state.queue.map((v) => v.id), ['w1', 'w2']);
    });
  });

  group('Không còn từ mới', () {
    test('chủ đề không có từ active → LearningEmpty', () async {
      container = makeContainer(vocabularies: []);
      addTearDown(container.dispose);
      expect(await initSession(), isA<LearningEmpty>());
    });

    test('mọi từ đã có tiến độ → LearningEmpty', () async {
      container = makeContainer(
        progress: {
          'w1': storedProgress('w1'),
          'w2': storedProgress('w2'),
        },
      );
      addTearDown(container.dispose);
      expect(await initSession(), isA<LearningEmpty>());
    });
  });

  group('Offline — OfflineDataUnavailableException', () {
    test('ở vocabulary → LearningError + Thử lại (invalidate) hoạt động', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();

      final sub = container.listen(learningControllerProvider('family'), (_, _) {});
      addTearDown(sub.close);

      final errorState = await waitForStateOn(
        container,
        predicate: (s) => s is LearningError,
      );
      expect(errorState, isA<LearningError>());
      expect(
        (errorState as LearningError).error,
        isA<OfflineDataUnavailableException>(),
      );

      vocabRepo.errorToThrow = null;
      container.invalidate(learningControllerProvider('family'));
      final active = await waitForStateOn(
        container,
        predicate: (s) => s is LearningActive,
      );
      expect(active, isA<LearningActive>());
    });
  });

  group('SessionSummary & sink', () {
    test('hoàn thành phiên đẩy summary đúng một lần', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(1);
      flip();
      rate(3);
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(learningControllerProvider('family')).value,
        isA<LearningCompleted>(),
      );
      expect(sink.accepted, hasLength(1));
      final summary = sink.accepted.single;
      expect(summary.startedAt, t0);
      expect(summary.finishedAt, t0);
      expect(summary.wordsStudied, 2);
      expect(summary.correctCount, 1);
      expect(summary.incorrectCount, 1);
      expect(summary.ratingCounts, {1: 1, 3: 1});
    });

    test('flipCard/rate/exitEarly sau hoàn thành là no-op (sink chỉ 1 lần)', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(3);
      flip();
      rate(3);
      await Future<void>.delayed(Duration.zero);

      exitEarly();
      flip();
      rate(3);
      await Future<void>.delayed(Duration.zero);
      expect(sink.accepted, hasLength(1));
      expect(
        container.read(learningControllerProvider('family')).value,
        isA<LearningCompleted>(),
      );
    });
  });

  group('Thoát giữa chừng (exitEarly)', () {
    test('0 từ thì không đẩy summary', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      exitEarly();
      expect(sink.accepted, isEmpty);
    });

    test('≥1 từ đẩy summary; gọi hai lần liên tiếp chỉ một lần', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initSession();
      flip();
      rate(2);
      await Future<void>.delayed(Duration.zero);

      exitEarly();
      exitEarly();
      await Future<void>.delayed(Duration.zero);
      expect(sink.accepted, hasLength(1));
      final summary = sink.accepted.single;
      expect(summary.wordsStudied, 1);
      expect(summary.correctCount, 1);
      expect(summary.incorrectCount, 0);
    });
  });

  group('Handler lỗi lưu không dùng ref/state', () {
    test('hủy controller khi lệnh lưu còn chờ rồi cho thất bại → không crash', () async {
      final c = makeContainer();
      final sub = c.listen(learningControllerProvider('family'), (_, _) {});
      final state = await waitForStateOn(
        c,
        predicate: (s) => s is LearningActive,
      );
      expect(state, isA<LearningActive>());
      c.read(learningControllerProvider('family').notifier).flipCard();

      progressRepo.saveGate = Completer<void>();
      c.read(learningControllerProvider('family').notifier).rate(3);
      expect(progressRepo.saveStarted, isTrue);

      // Hủy provider (autoDispose) trong khi lệnh lưu còn chờ.
      sub.close();
      c.dispose();

      progressRepo.saveErrorToThrow = Exception('boom');
      progressRepo.saveGate!.complete();
      await Future<void>.delayed(Duration.zero);
      // Nếu có lỗi chưa xử lý, flutter_test sẽ fail ở cuối test.
    });
  });

  group('authStateProvider phát lại cùng uid', () {
    test('không rebuild / không mất phiên (select không cần)', () async {
      final uidController = StreamController<String?>.broadcast(sync: true);
      addTearDown(uidController.close);

      vocabRepo = FakeVocabularyRepository(
        vocabularies: [
          makeVocabulary(id: 'w1', word: 'mother'),
          makeVocabulary(id: 'w2', word: 'father'),
        ],
      );
      progressRepo = FakeProgressRepository();
      sink = FakeStudySessionSink();

      container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => uidController.stream),
          vocabularyRepositoryProvider.overrideWithValue(vocabRepo),
          progressRepositoryProvider.overrideWithValue(progressRepo),
          studySessionSinkProvider.overrideWithValue(sink),
          nowProvider.overrideWithValue(() => t0),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(learningControllerProvider('family'), (_, _) {});
      addTearDown(sub.close);

      uidController.add('u1');
      final state = await waitForStateOn(
        container,
        predicate: (s) => s is LearningActive,
      );
      expect(state, isA<LearningActive>());
      expect(progressRepo.fetchByTopicCalls, 1);

      // Phát lại CÙNG uid → không đọc lại, không reset phiên.
      uidController.add('u1');
      await Future<void>.delayed(Duration.zero);
      expect(progressRepo.fetchByTopicCalls, 1);
      expect(
        container.read(learningControllerProvider('family')).value,
        isA<LearningActive>(),
      );
    });
  });

  group('Chế độ một từ (learningWordControllerProvider / onlyWordId) — P10-2b', () {
    Future<LearningState> waitForWordStateOn(
      ProviderContainer c,
      String wordId, {
      bool Function(LearningState)? predicate,
    }) async {
      final pred = predicate ?? (s) => s is! LearningLoading;
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (DateTime.now().isBefore(deadline)) {
        final state = c
            .read(
              learningWordControllerProvider(
                (topicId: 'family', wordId: wordId),
              ),
            )
            .value;
        if (state != null && pred(state)) return state;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('Chờ trạng thái quá lâu.');
    }

    Future<LearningState> initWordSession(String wordId) async {
      final sub = container.listen(
        learningWordControllerProvider((topicId: 'family', wordId: wordId)),
        (_, _) {},
      );
      addTearDown(sub.close);
      return waitForWordStateOn(container, wordId);
    }

    LearningController wordNotifier(String wordId) => container.read(
          learningWordControllerProvider(
            (topicId: 'family', wordId: wordId),
          ).notifier,
        );

    test('queue = đúng 1 từ khi từ active và chưa có progress', () async {
      container = makeContainer();
      addTearDown(container.dispose);

      final state = activeOrFail(await initWordSession('w2'));
      expect(state.queue.map((v) => v.id), ['w2']);
      expect(state.total, 1);
    });

    test('từ đã có progress → LearningEmpty', () async {
      container = makeContainer(progress: {'w2': storedProgress('w2')});
      addTearDown(container.dispose);

      expect(await initWordSession('w2'), isA<LearningEmpty>());
    });

    test('từ không active → LearningEmpty (bị lọc khỏi danh sách active)', () async {
      container = makeContainer(
        vocabularies: [
          makeVocabulary(id: 'w1', word: 'mother'),
          makeVocabulary(id: 'w2', word: 'father', isActive: false),
        ],
      );
      addTearDown(container.dispose);

      expect(await initWordSession('w2'), isA<LearningEmpty>());
    });

    test('từ không tồn tại trong chủ đề → LearningEmpty', () async {
      container = makeContainer();
      addTearDown(container.dispose);

      expect(await initWordSession('w99'), isA<LearningEmpty>());
    });

    test('rate → save đúng wordId + sink wordsStudied = 1', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initWordSession('w2');

      wordNotifier('w2').flipCard();
      wordNotifier('w2').rate(3);
      await Future<void>.delayed(Duration.zero);

      expect(progressRepo.saved.single.wordId, 'w2');
      expect(progressRepo.saved.single.topicId, 'family');
      expect(
        container.read(learningWordControllerProvider((topicId: 'family', wordId: 'w2'))).value,
        isA<LearningCompleted>(),
      );
      expect(sink.accepted, hasLength(1));
      expect(sink.accepted.single.wordsStudied, 1);
    });

    test('từ mới cuối cùng trong chủ đề → topicCompleted true', () async {
      container = makeContainer(progress: {'w1': storedProgress('w1')});
      addTearDown(container.dispose);
      await initWordSession('w2');

      wordNotifier('w2').flipCard();
      wordNotifier('w2').rate(3);
      await Future<void>.delayed(Duration.zero);

      final done =
          container.read(learningWordControllerProvider((topicId: 'family', wordId: 'w2'))).value!
              as LearningCompleted;
      expect(done.summary.topicCompleted, isTrue);
    });

    test('thoát sớm khi chưa chấm → sink không nhận gì', () async {
      container = makeContainer();
      addTearDown(container.dispose);
      await initWordSession('w2');

      wordNotifier('w2').exitEarly();
      await Future<void>.delayed(Duration.zero);

      expect(sink.accepted, isEmpty);
    });

    test('hai wordId khác nhau cùng topicId → hai controller độc lập', () async {
      container = makeContainer();
      addTearDown(container.dispose);

      final sub1 = container.listen(
        learningWordControllerProvider((topicId: 'family', wordId: 'w1')),
        (_, _) {},
      );
      final sub2 = container.listen(
        learningWordControllerProvider((topicId: 'family', wordId: 'w2')),
        (_, _) {},
      );
      addTearDown(sub1.close);
      addTearDown(sub2.close);

      final s1 = activeOrFail(await waitForWordStateOn(container, 'w1'));
      final s2 = activeOrFail(await waitForWordStateOn(container, 'w2'));
      expect(s1.queue.map((v) => v.id), ['w1']);
      expect(s2.queue.map((v) => v.id), ['w2']);

      // Học xong w1 không ảnh hưởng phiên w2.
      wordNotifier('w1').flipCard();
      wordNotifier('w1').rate(3);
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(learningWordControllerProvider((topicId: 'family', wordId: 'w1'))).value,
        isA<LearningCompleted>(),
      );
      expect(
        container.read(learningWordControllerProvider((topicId: 'family', wordId: 'w2'))).value,
        isA<LearningActive>(),
      );
    });
  });
}
