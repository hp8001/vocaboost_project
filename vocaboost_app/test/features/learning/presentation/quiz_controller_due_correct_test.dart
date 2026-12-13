import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/services/language_detection_service.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/quiz_engine.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_language_detection_service.dart';
import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Vocabulary vocab({
  required String id,
  required String word,
  required String meaning,
}) =>
    Vocabulary(
      id: id,
      word: word,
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
      isWeak: false,
      lastPronunciationConfidence: 0.9,
    );

List<Vocabulary> fourFamilyWords() => [
      vocab(id: 'w1', word: 'mother', meaning: 'mẹ'),
      vocab(id: 'w2', word: 'father', meaning: 'bố'),
      vocab(id: 'w3', word: 'sister', meaning: 'chị gái'),
      vocab(id: 'w4', word: 'grandmother', meaning: 'bà'),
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

AsyncNotifierProvider<QuizController, QuizState> qpFor(QuizMode mode) =>
    quizControllerProvider(mode);

void main() {
  final t0 = DateTime.utc(2026, 11, 20, 8, 0);
  final future = DateTime.utc(2026, 11, 22, 8, 0);

  late ProviderContainer container;
  late FakeVocabularyRepository vocabRepo;
  late FakeProgressRepository progressRepo;
  late FakeStudySessionSink sink;
  late FakeLanguageDetectionService detection;

  ProviderContainer makeContainer({
    QuizMode mode = QuizMode.multipleChoice,
    List<Vocabulary>? vocabs,
    Map<String, WordProgress>? progress,
    int seed = 42,
  }) {
    vocabRepo = FakeVocabularyRepository(
      vocabularies: vocabs ?? fourFamilyWords(),
    );
    progressRepo = FakeProgressRepository(progressByWord: progress ?? {});
    sink = FakeStudySessionSink();
    detection = FakeLanguageDetectionService();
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
        quizRandomProvider.overrideWithValue(math.Random(seed)),
        languageDetectionServiceProvider.overrideWithValue(detection),
      ],
    );
  }

  Future<QuizState> waitForStateOn(
    ProviderContainer c, {
    AsyncNotifierProvider<QuizController, QuizState>? provider,
    bool Function(QuizState)? predicate,
  }) async {
    final p = provider ?? qpFor(QuizMode.multipleChoice);
    final pred = predicate ?? (s) => s is! QuizLoading;
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = c.read(p).value;
      if (state != null && pred(state)) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ trạng thái quá lâu.');
  }

  Future<QuizState> initSession(QuizMode mode) async {
    final sub = container.listen(qpFor(mode), (_, _) {});
    addTearDown(sub.close);
    return waitForStateOn(container, provider: qpFor(mode));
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

  void answer(int index, QuizMode mode) =>
      container.read(qpFor(mode).notifier).answer(index);

  void next(QuizMode mode) =>
      container.read(qpFor(mode).notifier).continueNext();

  void exitEarly(QuizMode mode) =>
      container.read(qpFor(mode).notifier).exitEarly();

  Future<SubmitTextResult> submit(String text, QuizMode mode) =>
      container.read(qpFor(mode).notifier).submitText(text);

  void expectSummaryInvariants(SessionSummary summary) {
    expect(summary.dueCorrectCount, greaterThanOrEqualTo(0));
    expect(summary.dueCorrectCount, lessThanOrEqualTo(summary.correctCount));
  }

  group('Quiz dueCorrectCount — trắc nghiệm (answer)', () {
    test('đúng + đến hạn → mỗi câu +1 (hoàn thành phiên)', () async {
      container = makeContainer(progress: fourDueProgress());
      var s = activeOrFail(await initSession(QuizMode.multipleChoice));
      for (var i = 0; i < s.total; i++) {
        answer(correctIndexOf(s), QuizMode.multipleChoice);
        if (i + 1 < s.total) {
          next(QuizMode.multipleChoice);
          s = activeOrFail(
              container.read(qpFor(QuizMode.multipleChoice)).value!);
        }
      }
      next(QuizMode.multipleChoice);
      final done =
          container.read(qpFor(QuizMode.multipleChoice)).value! as QuizCompleted;
      expect(done.summary.dueCorrectCount, 4);
      expect(done.summary.correctCount, 4);
      expect(done.summary.incorrectCount, 0);
      expectSummaryInvariants(done.summary);
    });

    test('đúng + chưa đến hạn → 0', () async {
      final progress = {
        for (final w in ['w1', 'w2', 'w3', 'w4'])
          w: makeProgress(wordId: w, next: future),
      };
      container = makeContainer(progress: progress);
      var s = activeOrFail(await initSession(QuizMode.multipleChoice));
      for (var i = 0; i < s.total; i++) {
        answer(correctIndexOf(s), QuizMode.multipleChoice);
        if (i + 1 < s.total) {
          next(QuizMode.multipleChoice);
          s = activeOrFail(
              container.read(qpFor(QuizMode.multipleChoice)).value!);
        }
      }
      next(QuizMode.multipleChoice);
      final done =
          container.read(qpFor(QuizMode.multipleChoice)).value! as QuizCompleted;
      expect(done.summary.dueCorrectCount, 0);
      expect(done.summary.correctCount, 4);
      expectSummaryInvariants(done.summary);
    });

    test('sai + đến hạn → 0', () async {
      container = makeContainer(progress: fourDueProgress());
      var s = activeOrFail(await initSession(QuizMode.multipleChoice));
      for (var i = 0; i < s.total; i++) {
        answer(wrongIndexOf(s), QuizMode.multipleChoice);
        if (i + 1 < s.total) {
          next(QuizMode.multipleChoice);
          s = activeOrFail(
              container.read(qpFor(QuizMode.multipleChoice)).value!);
        }
      }
      next(QuizMode.multipleChoice);
      final done =
          container.read(qpFor(QuizMode.multipleChoice)).value! as QuizCompleted;
      expect(done.summary.dueCorrectCount, 0);
      expect(done.summary.incorrectCount, 4);
      expectSummaryInvariants(done.summary);
    });

    test('sai + chưa đến hạn → 0', () async {
      final progress = {
        for (final w in ['w1', 'w2', 'w3', 'w4'])
          w: makeProgress(wordId: w, next: future),
      };
      container = makeContainer(progress: progress);
      var s = activeOrFail(await initSession(QuizMode.multipleChoice));
      for (var i = 0; i < s.total; i++) {
        answer(wrongIndexOf(s), QuizMode.multipleChoice);
        if (i + 1 < s.total) {
          next(QuizMode.multipleChoice);
          s = activeOrFail(
              container.read(qpFor(QuizMode.multipleChoice)).value!);
        }
      }
      next(QuizMode.multipleChoice);
      final done =
          container.read(qpFor(QuizMode.multipleChoice)).value! as QuizCompleted;
      expect(done.summary.dueCorrectCount, 0);
      expect(done.summary.incorrectCount, 4);
      expectSummaryInvariants(done.summary);
    });

    test('hỗn hợp: đúng due + sai due + đúng chưa due + sai chưa due → 1', () async {
      final progress = {
        'w1': makeProgress(
            wordId: 'w1', next: DateTime.utc(2026, 11, 18, 8, 0)),
        'w2': makeProgress(
            wordId: 'w2', next: DateTime.utc(2026, 11, 19, 8, 0)),
        'w3': makeProgress(wordId: 'w3', next: future),
        'w4': makeProgress(wordId: 'w4', next: future),
      };
      container = makeContainer(progress: progress);
      var s = activeOrFail(await initSession(QuizMode.multipleChoice));

      expect(s.current.vocab.id, 'w1'); // đến hạn → đúng
      answer(correctIndexOf(s), QuizMode.multipleChoice);
      next(QuizMode.multipleChoice);
      s = activeOrFail(container.read(qpFor(QuizMode.multipleChoice)).value!);

      expect(s.current.vocab.id, 'w2'); // đến hạn → sai
      answer(wrongIndexOf(s), QuizMode.multipleChoice);
      next(QuizMode.multipleChoice);
      s = activeOrFail(container.read(qpFor(QuizMode.multipleChoice)).value!);

      expect(s.current.vocab.id, 'w3'); // chưa đến hạn → đúng
      answer(correctIndexOf(s), QuizMode.multipleChoice);
      next(QuizMode.multipleChoice);
      s = activeOrFail(container.read(qpFor(QuizMode.multipleChoice)).value!);

      expect(s.current.vocab.id, 'w4'); // chưa đến hạn → sai
      answer(wrongIndexOf(s), QuizMode.multipleChoice);
      next(QuizMode.multipleChoice);

      final done =
          container.read(qpFor(QuizMode.multipleChoice)).value! as QuizCompleted;
      expect(done.summary.dueCorrectCount, 1);
      expect(done.summary.correctCount, 2);
      expect(done.summary.incorrectCount, 2);
      expect(done.summary.ratingCounts, {1: 2, 3: 2});
      expectSummaryInvariants(done.summary);
    });

    test('thoát sớm: đúng + đến hạn vẫn giữ giá trị (1)', () async {
      container = makeContainer(progress: fourDueProgress());
      final s = activeOrFail(await initSession(QuizMode.multipleChoice));
      answer(correctIndexOf(s), QuizMode.multipleChoice);
      exitEarly(QuizMode.multipleChoice);

      expect(sink.accepted, hasLength(1));
      final summary = sink.accepted.single;
      expect(summary.dueCorrectCount, 1);
      expect(summary.correctCount, 1);
      expectSummaryInvariants(summary);
    });

    test('các trường cũ không đổi (wordsStudied/correct/incorrect/ratingCounts)', () async {
      container = makeContainer(progress: fourDueProgress());
      var s = activeOrFail(await initSession(QuizMode.multipleChoice));
      for (var i = 0; i < s.total; i++) {
        answer(correctIndexOf(s), QuizMode.multipleChoice);
        if (i + 1 < s.total) {
          next(QuizMode.multipleChoice);
          s = activeOrFail(
              container.read(qpFor(QuizMode.multipleChoice)).value!);
        }
      }
      next(QuizMode.multipleChoice);

      final done =
          container.read(qpFor(QuizMode.multipleChoice)).value! as QuizCompleted;
      expect(done.summary.wordsStudied, 4);
      expect(done.summary.sessionType, SessionType.quiz);
      expect(done.summary.ratingCounts, {3: 4});
      expectSummaryInvariants(done.summary);
    });
  });

  group('Quiz dueCorrectCount — nghe và gõ (submitText)', () {
    test('đúng + đến hạn → mỗi câu +1 (hoàn thành phiên)', () async {
      container = makeContainer(
          mode: QuizMode.listening, progress: fourDueProgress());
      var s = activeOrFail(await initSession(QuizMode.listening));
      for (var i = 0; i < s.total; i++) {
        final current = activeOrFail(
            container.read(qpFor(QuizMode.listening)).value!);
        expect(await submit(current.current.vocab.word, QuizMode.listening),
            SubmitTextResult.accepted);
        if (i + 1 < s.total) {
          next(QuizMode.listening);
        }
      }
      next(QuizMode.listening);
      final done =
          container.read(qpFor(QuizMode.listening)).value! as QuizCompleted;
      expect(done.summary.dueCorrectCount, 4);
      expect(done.summary.correctCount, 4);
      expectSummaryInvariants(done.summary);
    });

    test('đúng + chưa đến hạn → 0 (thoát sớm)', () async {
      final progress = {
        for (final w in ['w1', 'w2', 'w3', 'w4'])
          w: makeProgress(wordId: w, next: future),
      };
      container = makeContainer(mode: QuizMode.listening, progress: progress);
      await initSession(QuizMode.listening);
      final current = activeOrFail(
          container.read(qpFor(QuizMode.listening)).value!);
      expect(await submit(current.current.vocab.word, QuizMode.listening),
          SubmitTextResult.accepted);
      exitEarly(QuizMode.listening);

      final summary = sink.accepted.single;
      expect(summary.dueCorrectCount, 0);
      expect(summary.correctCount, 1);
      expectSummaryInvariants(summary);
    });

    test('sai + đến hạn → 0 (thoát sớm)', () async {
      container = makeContainer(
          mode: QuizMode.listening, progress: fourDueProgress());
      await initSession(QuizMode.listening);
      final current = activeOrFail(
          container.read(qpFor(QuizMode.listening)).value!);
      expect(await submit('${current.current.vocab.word}zz', QuizMode.listening),
          SubmitTextResult.accepted);
      exitEarly(QuizMode.listening);

      final summary = sink.accepted.single;
      expect(summary.dueCorrectCount, 0);
      expect(summary.incorrectCount, 1);
      expectSummaryInvariants(summary);
    });

    test('thoát sớm giữa chừng giữ giá trị đúng (đúng due → 1)', () async {
      container = makeContainer(
          mode: QuizMode.listening, progress: fourDueProgress());
      await initSession(QuizMode.listening);
      expect(await submit('mother', QuizMode.listening),
          SubmitTextResult.accepted);
      exitEarly(QuizMode.listening);

      expect(sink.accepted, hasLength(1));
      final summary = sink.accepted.single;
      expect(summary.dueCorrectCount, 1);
      expect(summary.correctCount, 1);
      expectSummaryInvariants(summary);
    });
  });

  group('Một từ chỉ được hỏi một lần mỗi phiên', () {
    test('trắc nghiệm: questions không chứa wordId trùng', () async {
      container = makeContainer(progress: fourDueProgress());
      final s = activeOrFail(await initSession(QuizMode.multipleChoice));
      final ids = s.questions.map((q) => q.vocab.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('nghe và gõ: questions không chứa wordId trùng', () async {
      container = makeContainer(
          mode: QuizMode.listening, progress: fourDueProgress());
      final s = activeOrFail(await initSession(QuizMode.listening));
      final ids = s.questions.map((q) => q.vocab.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });
}
