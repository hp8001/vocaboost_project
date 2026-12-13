import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/quiz_engine.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Vocabulary vocab({required String id, required String meaning}) => Vocabulary(
      id: id,
      word: id,
      meaning: meaning,
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: 'family',
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: true,
    );

WordProgress makeProgress({
  required String wordId,
  DateTime? next,
  bool isWeak = false,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: next ?? DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 3,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: isWeak,
      lastPronunciationConfidence: 0.9,
    );

List<Vocabulary> fourFamilyWords() => [
      vocab(id: 'w1', meaning: 'mẹ'),
      vocab(id: 'w2', meaning: 'bố'),
      vocab(id: 'w3', meaning: 'chị gái'),
      vocab(id: 'w4', meaning: 'bà'),
    ];

Map<String, WordProgress> fourDueProgress() => {
      'w1': makeProgress(
          wordId: 'w1', next: DateTime.utc(2026, 11, 18, 8, 0)),
      'w2': makeProgress(
          wordId: 'w2', next: DateTime.utc(2026, 11, 19, 8, 0)),
      'w3': makeProgress(
          wordId: 'w3', next: DateTime.utc(2026, 11, 20, 0, 0)),
      'w4': makeProgress(
          wordId: 'w4', next: DateTime.utc(2026, 11, 20, 6, 0)),
    };

AsyncNotifierProvider<QuizController, QuizState> get qp =>
    quizControllerProvider(QuizMode.multipleChoice);

void main() {
  final t0 = DateTime.utc(2026, 11, 20, 8, 0);
  final future = DateTime.utc(2026, 11, 22, 8, 0);

  late ProviderContainer container;
  late FakeVocabularyRepository vocabRepo;
  late FakeProgressRepository progressRepo;
  late FakeStudySessionSink sink;


  ProviderContainer makeContainer({
    List<Vocabulary>? vocabs,
    Map<String, WordProgress>? progress,
    StreamController<String?>? uidController,
    int seed = 42,
  }) {
    vocabRepo = FakeVocabularyRepository(
      vocabularies: vocabs ?? fourFamilyWords(),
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
        quizRandomProvider.overrideWithValue(math.Random(seed)),
      ],
    );
  }

  Future<QuizState> waitForStateOn(
    ProviderContainer c, {
    bool Function(QuizState)? predicate,
  }) async {
    final pred = predicate ?? (s) => s is! QuizLoading;
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = c.read(qp).value;
      if (state != null && pred(state)) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ trạng thái quá lâu.');
  }

  Future<QuizState> initSession() async {
    final sub = container.listen(qp, (_, _) {});
    addTearDown(sub.close);
    return waitForStateOn(container);
  }

  QuizActive activeOrFail(QuizState s) {
    expect(s, isA<QuizActive>());
    return s as QuizActive;
  }

  int correctIndexOf(QuizActive a) =>
      a.current.options.indexWhere((o) => o.id == a.current.vocab.id);

  int wrongIndexOf(QuizActive a) {
    final correct = correctIndexOf(a);
    return correct == 0 ? 1 : 0;
  }

  void answer(int index) =>
      container.read(qp.notifier).answer(index);

  void next() => container.read(qp.notifier).continueNext();

  void exitEarly() => container.read(qp.notifier).exitEarly();

  group('khởi tạo & chấm câu trả lời', () {
    test('khởi tạo: pool đến hạn sắp theo ngày, câu hỏi đủ 4 đáp án', () async {
      container = makeContainer(progress: fourDueProgress());
      final s = activeOrFail(await initSession());
      expect(s.total, 4);
      expect(s.current.vocab.id, 'w1');
      expect(s.current.options.length, 4);
      expect(s.rated, isEmpty);
      expect(s.result, isNull);
    });

    test('trả lời đúng câu đầu: lưu tiến độ rating Good (3), kết quả đúng', () async {
      container = makeContainer(progress: fourDueProgress());
      final s = activeOrFail(await initSession());
      answer(correctIndexOf(s));
      final after = activeOrFail(container.read(qp).value!);

      expect(progressRepo.saved.length, 1);
      expect(progressRepo.saved.single.wordId, 'w1');
      expect(progressRepo.saved.single.lastRating, 3);
      expect(after.result!.isCorrect, isTrue);
      expect(after.rated, {'w1'});
    });

    test('chống nhấn đúp: trả lời lần 2 không lưu thêm, không đổi kết quả', () async {
      container = makeContainer(progress: fourDueProgress());
      final s = activeOrFail(await initSession());
      answer(correctIndexOf(s));
      final before = container.read(qp).value! as QuizActive;
      answer(correctIndexOf(before));

      expect(progressRepo.saved.length, 1);
      final after = container.read(qp).value! as QuizActive;
      expect(after.result, before.result);
    });

    test('đúng mà chưa đến hạn: không lưu tiến độ (chỉ tính điểm phiên)', () async {
      final progress = {
        for (final w in ['w1', 'w2', 'w3', 'w4'])
          w: makeProgress(wordId: w, next: future),
      };
      container = makeContainer(progress: progress);
      final s = activeOrFail(await initSession());
      answer(correctIndexOf(s));

      expect(progressRepo.saved, isEmpty);
      final after = container.read(qp).value! as QuizActive;
      expect(after.result!.isCorrect, isTrue);
    });

    test('sai mà chưa đến hạn: luôn lưu Again (1)', () async {
      final progress = {
        for (final w in ['w1', 'w2', 'w3', 'w4'])
          w: makeProgress(wordId: w, next: future),
      };
      container = makeContainer(progress: progress);
      final s = activeOrFail(await initSession());
      answer(wrongIndexOf(s));

      expect(progressRepo.saved.length, 1);
      expect(progressRepo.saved.single.lastRating, 1);
      final after = container.read(qp).value! as QuizActive;
      expect(after.result!.isCorrect, isFalse);
    });

    test('đúng đến hạn lưu Good; đúng chưa đến hạn không lưu (cùng phiên)', () async {
      final progress = {
        'w1': makeProgress(
            wordId: 'w1', next: DateTime.utc(2026, 11, 18, 8, 0)),
        'w2': makeProgress(
            wordId: 'w2', next: DateTime.utc(2026, 11, 19, 8, 0)),
        'w3': makeProgress(wordId: 'w3', next: future),
        'w4': makeProgress(wordId: 'w4', next: future),
      };
      container = makeContainer(progress: progress);
      var s = activeOrFail(await initSession());

      // Hai câu đầu là từ đến hạn (w1, w2) — trả lời đúng → lưu Good.
      expect(s.current.vocab.id, 'w1');
      answer(correctIndexOf(s));
      next();
      s = activeOrFail(container.read(qp).value!);
      expect(s.current.vocab.id, 'w2');
      answer(correctIndexOf(s));
      next();
      s = activeOrFail(container.read(qp).value!);

      // Câu thứ ba là từ chưa đến hạn — trả lời đúng → KHÔNG lưu thêm.
      expect(progressRepo.saved.length, 2);
      answer(correctIndexOf(s));
      expect(progressRepo.saved.length, 2);
    });
  });

  group('hoàn thành & thoát sớm', () {
    test('hoàn thành đủ câu → QuizCompleted + sink đúng 1 lần sessionType quiz',
        () async {
      container = makeContainer(progress: fourDueProgress());
      var s = activeOrFail(await initSession());
      for (var i = 0; i < s.total; i++) {
        answer(correctIndexOf(s));
        if (i + 1 < s.total) {
          next();
          s = activeOrFail(container.read(qp).value!);
        }
      }
      next(); // câu cuối → hoàn thành

      final done = container.read(qp).value! as QuizCompleted;
      expect(done.summary.wordsStudied, 4);
      expect(done.summary.correctCount, 4);
      expect(done.summary.incorrectCount, 0);
      expect(done.summary.sessionType, SessionType.quiz);
      expect(sink.accepted.length, 1);
      expect(sink.accepted.single.sessionType, SessionType.quiz);
      expect(container.read(qp.notifier).anyProgressSaved, isTrue);
    });

    test('thoát sớm ≥1 câu → sink một lần; sau đó continueNext là no-op',
        () async {
      container = makeContainer(progress: fourDueProgress());
      final s = activeOrFail(await initSession());
      answer(correctIndexOf(s));
      exitEarly();

      expect(sink.accepted.length, 1);
      expect(sink.accepted.single.sessionType, SessionType.quiz);
      expect(sink.accepted.single.wordsStudied, 1);

      next();
      expect(container.read(qp).value, isA<QuizActive>());
      expect(sink.accepted.length, 1);
    });

    test('thoát sớm khi chưa trả lời câu nào: không gọi sink', () async {
      container = makeContainer(progress: fourDueProgress());
      await initSession();
      exitEarly();
      expect(sink.accepted, isEmpty);
    });
  });

  group('Empty / Error', () {
    test('ít hơn 4 từ đã học → QuizEmpty', () async {
      container = makeContainer(
        progress: {
          'w1': makeProgress(wordId: 'w1'),
          'w2': makeProgress(wordId: 'w2'),
        },
      );
      final s = await initSession();
      expect(s, isA<QuizEmpty>());
    });

    test('sau khi loại từ thiếu nhiễu còn <4 câu → QuizEmpty', () async {
      // 4 từ đã học nhưng chỉ có 3 nghĩa phân biệt → chỉ 2 câu hỏi khả dụng.
      final vocabs = [
        vocab(id: 'wa', meaning: 'mẹ'),
        vocab(id: 'wb', meaning: 'bố'),
        vocab(id: 'wc', meaning: 'bà'),
        vocab(id: 'wd', meaning: 'Mẹ'), // trùng nghĩa (hoa thường)
      ];
      final progress = {
        for (final w in ['wa', 'wb', 'wc', 'wd'])
          w: makeProgress(wordId: w),
      };
      container = makeContainer(vocabs: vocabs, progress: progress);
      final s = await initSession();
      expect(s, isA<QuizEmpty>());
    });

    test('OfflineDataUnavailableException → QuizError', () async {
      container = makeContainer(progress: fourDueProgress());
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();
      final s = await initSession();
      expect(s, isA<QuizError>());
    });
  });

  group('auth', () {
    test('auth loading → QuizLoading; chưa đăng nhập → QuizError', () async {
      final uidController = StreamController<String?>.broadcast(sync: true);
      container = makeContainer(uidController: uidController);
      final sub = container.listen(qp, (_, _) {});
      addTearDown(sub.close);
      addTearDown(uidController.close);

      final loading = await waitForStateOn(
        container,
        predicate: (s) => s is QuizLoading,
      );
      expect(loading, isA<QuizLoading>());

      uidController.add(null);
      final error = await waitForStateOn(
        container,
        predicate: (s) => s is QuizError,
      );
      expect(error, isA<QuizError>());
    });
  });
}

