import 'dart:async';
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
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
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

AsyncNotifierProvider<QuizController, QuizState> get qp =>
    quizControllerProvider(QuizMode.listening);

void main() {
  final t0 = DateTime.utc(2026, 11, 20, 8, 0);
  final future = DateTime.utc(2026, 11, 22, 8, 0);

  late ProviderContainer container;
  late FakeVocabularyRepository vocabRepo;
  late FakeProgressRepository progressRepo;
  late FakeStudySessionSink sink;
  late FakeLanguageDetectionService detection;

  ProviderContainer makeContainer({
    List<Vocabulary>? vocabs,
    Map<String, WordProgress>? progress,
    StreamController<String?>? uidController,
    FakeLanguageDetectionService? languageDetection,
    int seed = 42,
  }) {
    vocabRepo = FakeVocabularyRepository(
      vocabularies: vocabs ?? fourFamilyWords(),
    );
    progressRepo = FakeProgressRepository(progressByWord: progress ?? {});
    sink = FakeStudySessionSink();
    detection = languageDetection ?? FakeLanguageDetectionService();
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
        languageDetectionServiceProvider.overrideWithValue(detection),
      ],
    );
  }

  Future<QuizState> waitForStateOn(
    ProviderContainer c, {
    AsyncNotifierProvider<QuizController, QuizState>? provider,
    bool Function(QuizState)? predicate,
  }) async {
    final p = provider ?? qp;
    final pred = predicate ?? (s) => s is! QuizLoading;
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = c.read(p).value;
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

  Future<SubmitTextResult> submit(String text) =>
      container.read(qp.notifier).submitText(text);

  group('khởi tạo & chấm câu trả lời (listening)', () {
    test('khởi tạo: pool đến hạn sắp theo ngày, options rỗng', () async {
      container = makeContainer(progress: fourDueProgress());
      final s = activeOrFail(await initSession());
      expect(s.total, 4);
      expect(s.current.vocab.id, 'w1');
      expect(s.current.options, isEmpty);
      expect(s.rated, isEmpty);
      expect(s.fillResult, isNull);
    });

    test('đúng + đến hạn → lưu Good (3), kết quả đúng', () async {
      container = makeContainer(progress: fourDueProgress());
      await initSession();
      final result = await submit('mother');

      expect(result, SubmitTextResult.accepted);
      expect(progressRepo.saved.length, 1);
      expect(progressRepo.saved.single.wordId, 'w1');
      expect(progressRepo.saved.single.lastRating, 3);
      final after = activeOrFail(container.read(qp).value!);
      expect(after.fillResult!.isCorrect, isTrue);
      expect(after.fillResult!.typedText, 'mother');
      expect(after.rated, {'w1'});
    });

    test('đúng + chưa đến hạn → không lưu (chỉ tính điểm phiên)', () async {
      final progress = {
        for (final w in ['w1', 'w2', 'w3', 'w4'])
          w: makeProgress(wordId: w, next: future),
      };
      container = makeContainer(progress: progress);
      final s = activeOrFail(await initSession());
      final result = await submit(s.current.vocab.word);

      expect(result, SubmitTextResult.accepted);
      expect(progressRepo.saved, isEmpty);
      final after = activeOrFail(container.read(qp).value!);
      expect(after.fillResult!.isCorrect, isTrue);
    });

    test('sai + chưa đến hạn → luôn lưu Again (1)', () async {
      final progress = {
        for (final w in ['w1', 'w2', 'w3', 'w4'])
          w: makeProgress(wordId: w, next: future),
      };
      container = makeContainer(progress: progress);
      final s = activeOrFail(await initSession());
      final result = await submit('${s.current.vocab.word}zz');

      expect(result, SubmitTextResult.accepted);
      expect(progressRepo.saved.length, 1);
      expect(progressRepo.saved.single.lastRating, 1);
      final after = activeOrFail(container.read(qp).value!);
      expect(after.fillResult!.isCorrect, isFalse);
    });

    test('trả lời đúng bằng hoa/thường + khoảng trắng thừa', () async {
      container = makeContainer(progress: fourDueProgress());
      final s = activeOrFail(await initSession());
      final correctWord = s.current.vocab.word;
      final result = await submit('  ${correctWord.toUpperCase()}  ');
      expect(result, SubmitTextResult.accepted);
      final after = activeOrFail(container.read(qp).value!);
      expect(after.fillResult!.isCorrect, isTrue);
    });

    test('chuỗi rỗng sau trim → empty, không làm gì', () async {
      container = makeContainer(progress: fourDueProgress());
      await initSession();
      final result = await submit('   ');
      expect(result, SubmitTextResult.empty);
      expect(progressRepo.saved, isEmpty);
      expect(activeOrFail(container.read(qp).value!).fillResult, isNull);
    });
  });

  group('nhận diện ngôn ngữ', () {
    test('gõ tiếng Việt → notEnglish: không tính lượt/không lưu/state không đổi/nhập lại được', () async {
      final detect = FakeLanguageDetectionService(
        onDetect: (text) =>
            const HeuristicLanguageDetectionService().detectLanguageCode(text),
      );
      container = makeContainer(
        progress: fourDueProgress(),
        languageDetection: detect,
      );
      await initSession();
      final result = await submit('mẹ');

      expect(result, SubmitTextResult.notEnglish);
      expect(detection.calls, ['mẹ']);
      expect(progressRepo.saved, isEmpty);
      final after = activeOrFail(container.read(qp).value!);
      expect(after.fillResult, isNull);
      expect(after.rated, isEmpty);

      final ok = await submit('mother');
      expect(ok, SubmitTextResult.accepted);
      expect(
        activeOrFail(container.read(qp).value!).fillResult!.isCorrect,
        isTrue,
      );
    });
  });

  group('chống gửi đúp', () {
    test('đang chờ nhận diện → busy', () async {
      final detectionGate = FakeLanguageDetectionService()
        ..gate = Completer<String>();
      container = makeContainer(
        progress: fourDueProgress(),
        languageDetection: detectionGate,
      );
      await initSession();

      final first = submit('mother');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(detectionGate.detectStarted, isTrue);

      final second = await submit('father');
      expect(second, SubmitTextResult.busy);

      detectionGate.gate!.complete('en');
      final firstResult = await first;
      expect(firstResult, SubmitTextResult.accepted);
      expect(progressRepo.saved.length, 1);
    });

    test('câu đã có kết quả → ignored', () async {
      container = makeContainer(progress: fourDueProgress());
      await initSession();
      expect(await submit('mother'), SubmitTextResult.accepted);
      expect(await submit('mother'), SubmitTextResult.ignored);
      expect(progressRepo.saved.length, 1);
    });
  });

  group('thoát sớm / hủy trong lúc đang chờ nhận diện', () {
    test('thoát sớm khi đang chờ → không crash, không lưu câu đang chờ, sink 1 lần', () async {
      final gate = Completer<String>();
      final detectionGate = FakeLanguageDetectionService(
        onDetect: (t) => t == 'father' ? gate.future : Future<String>.value('en'),
      );
      container = makeContainer(
        progress: fourDueProgress(),
        languageDetection: detectionGate,
      );
      var s = activeOrFail(await initSession());

      expect(await submit('mother'), SubmitTextResult.accepted);
      container.read(qp.notifier).continueNext();
      s = activeOrFail(container.read(qp).value!);
      expect(s.current.vocab.id, 'w2');

      final pending = submit('father');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      container.read(qp.notifier).exitEarly();
      expect(sink.accepted.length, 1);
      expect(sink.accepted.single.sessionType, SessionType.quiz);
      expect(sink.accepted.single.wordsStudied, 1);

      gate.complete('en');
      final result = await pending;
      expect(result, SubmitTextResult.ignored);
      expect(progressRepo.saved.where((p) => p.wordId == 'w2'), isEmpty);
      expect(sink.accepted.length, 1);
      final state = container.read(qp).value! as QuizActive;
      expect(state.fillResult, isNull);
    });

    test('hủy controller khi đang chờ → không crash, không lưu', () async {
      final detectionGate = FakeLanguageDetectionService()
        ..gate = Completer<String>();
      container = makeContainer(
        progress: fourDueProgress(),
        languageDetection: detectionGate,
      );
      final sub = container.listen(qp, (_, _) {});
      await waitForStateOn(container);

      final pending = submit('mother');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      sub.close();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      detectionGate.gate!.complete('en');
      final result = await pending;
      expect(result, SubmitTextResult.ignored);
      expect(progressRepo.saved, isEmpty);
    });
  });

  group('hoàn thành & thoát sớm', () {
    test('hoàn thành đủ câu → QuizCompleted + sink đúng 1 lần sessionType quiz', () async {
      container = makeContainer(progress: fourDueProgress());
      var s = activeOrFail(await initSession());
      for (var i = 0; i < s.total; i++) {
        final current = activeOrFail(container.read(qp).value!);
        final result = await submit(current.current.vocab.word);
        expect(result, SubmitTextResult.accepted);
        if (i + 1 < s.total) {
          container.read(qp.notifier).continueNext();
        }
      }
      container.read(qp.notifier).continueNext();

      final done = container.read(qp).value! as QuizCompleted;
      expect(done.summary.wordsStudied, 4);
      expect(done.summary.correctCount, 4);
      expect(done.summary.incorrectCount, 0);
      expect(done.summary.sessionType, SessionType.quiz);
      expect(sink.accepted.length, 1);
      expect(sink.accepted.single.sessionType, SessionType.quiz);
      expect(container.read(qp.notifier).anyProgressSaved, isTrue);
    });

    test('thoát sớm ≥1 câu → sink một lần; sau đó continueNext là no-op', () async {
      container = makeContainer(progress: fourDueProgress());
      await initSession();
      expect(await submit('mother'), SubmitTextResult.accepted);
      container.read(qp.notifier).exitEarly();

      expect(sink.accepted.length, 1);
      expect(sink.accepted.single.sessionType, SessionType.quiz);
      expect(sink.accepted.single.wordsStudied, 1);

      container.read(qp.notifier).continueNext();
      expect(container.read(qp).value, isA<QuizActive>());
      expect(sink.accepted.length, 1);
    });

    test('thoát sớm khi chưa trả lời câu nào: không gọi sink', () async {
      container = makeContainer(progress: fourDueProgress());
      await initSession();
      container.read(qp.notifier).exitEarly();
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

  group('submitText với chế độ khác', () {
    test('MC → luôn trả ignored, không lưu, không đổi state', () async {
      container = makeContainer(progress: fourDueProgress());
      final mcQp = quizControllerProvider(QuizMode.multipleChoice);
      final sub = container.listen(mcQp, (_, _) {});
      addTearDown(sub.close);
      final s = await waitForStateOn(container, provider: mcQp);
      expect(s, isA<QuizActive>());

      final result = await container.read(mcQp.notifier).submitText('mother');
      expect(result, SubmitTextResult.ignored);
      expect(progressRepo.saved, isEmpty);
      final after = activeOrFail(container.read(mcQp).value!);
      expect(after.result, isNull);
      expect(after.fillResult, isNull);
      expect(after.rated, isEmpty);
    });
  });
}
