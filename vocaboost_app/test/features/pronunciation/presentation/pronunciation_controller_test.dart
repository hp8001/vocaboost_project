import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/services/ml_kit_language_detection_service.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/pronunciation/data/speech_to_text_service.dart';
import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_score.dart';
import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_result.dart';
import 'package:vocaboost_app/features/pronunciation/presentation/providers/pronunciation_providers.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_pronunciation_services.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

final _t0 = DateTime.utc(2026, 12, 4, 8, 0);

Vocabulary v(String id, String word, {bool isActive = true}) => Vocabulary(
      id: id,
      word: word,
      meaning: 'nghĩa',
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: 'family',
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: isActive,
    );

WordProgress p(String wordId, {double score = 80}) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: _t0.subtract(const Duration(days: 1)),
      lastReviewDate: _t0.subtract(const Duration(days: 2)),
      totalReviews: 3,
      correctReviews: 2,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: score,
      isWeak: false,
    );

AsyncNotifierProvider<PronunciationController, PronunciationState> get pp =>
    pronunciationControllerProvider;

void main() {
  late ProviderContainer container;
  late FakeProgressRepository progressRepo;
  late FakeVocabularyRepository vocabRepo;
  late GatedSpeechRecognitionService speech;
  late FakeMlKitLanguageDetectionService mlKit;
  late RecordingTtsService tts;
  late List<String> events;
  late FakeStudySessionSink sessionSink;

  ProviderContainer makeContainer({
    List<Vocabulary>? vocabs,
    Map<String, WordProgress>? progress,
    FakeStudySessionSink? sink,
  }) {
    events = [];
    vocabRepo = FakeVocabularyRepository(vocabularies: vocabs ?? const []);
    progressRepo = FakeProgressRepository(progressByWord: progress ?? {});
    speech = GatedSpeechRecognitionService(events);
    mlKit = FakeMlKitLanguageDetectionService();
    tts = RecordingTtsService(events);
    sessionSink = sink ?? FakeStudySessionSink();
    return ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        vocabularyRepositoryProvider.overrideWithValue(vocabRepo),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(topics: topicsForVocabs(vocabRepo.vocabularies)),
        ),
        progressRepositoryProvider.overrideWithValue(progressRepo),
        nowProvider.overrideWithValue(() => _t0),
        quizRandomProvider.overrideWithValue(math.Random(42)),
        ttsServiceProvider.overrideWithValue(tts),
        speechRecognitionServiceProvider.overrideWithValue(speech),
        mlKitLanguageDetectionServiceProvider.overrideWithValue(mlKit),
        studySessionSinkProvider.overrideWithValue(sessionSink),
      ],
    );
  }

  Future<PronunciationState> waitForStateOn(
    ProviderContainer c, {
    bool Function(PronunciationState)? predicate,
  }) async {
    final pred = predicate ?? (s) => s is! PronunciationLoading;
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = c.read(pp).value;
      if (state != null && pred(state)) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ trạng thái quá lâu.');
  }

  Future<PronunciationState> initSession() async {
    final sub = container.listen(pp, (_, _) {});
    addTearDown(sub.close);
    return waitForStateOn(container);
  }

  PronunciationActive activeOrFail(PronunciationState s) {
    expect(s, isA<PronunciationActive>());
    return s as PronunciationActive;
  }

  group('khởi tạo: Active / Empty', () {
    test('có từ đã học → PronunciationActive, sắp theo pronunciationBestScore', () async {
      container = makeContainer(
        vocabs: [
          v('w1', 'banana'),
          v('w2', 'apple'),
          v('w3', 'cat'),
        ],
        progress: {
          'w1': p('w1', score: 80),
          'w2': p('w2', score: 50),
          'w3': p('w3', score: 60),
        },
      );
      final s = activeOrFail(await initSession());
      expect(s.words.map((e) => e.id).toList(), ['w2', 'w3', 'w1']);
      expect(s.phase, PronunciationPhase.ready);
      expect(s.current.id, 'w2');
    });

    test('chưa có từ đã học → PronunciationEmpty', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: const {},
      );
      final s = await initSession();
      expect(s, isA<PronunciationEmpty>());
    });
  });

  group('chế độ một từ', () {
    Future<PronunciationState> initWordSession(String wordId) async {
      final provider = pronunciationWordControllerProvider(wordId);
      final sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (DateTime.now().isBefore(deadline)) {
        final state = container.read(provider).value;
        if (state != null && state is! PronunciationLoading) return state;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('Chờ trạng thái một từ quá lâu.');
    }

    test('wordId hợp lệ → chỉ một từ đó dù có từ khác điểm thấp hơn', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana'), v('w2', 'apple')],
        progress: {'w1': p('w1', score: 80), 'w2': p('w2', score: 10)},
      );
      final s = activeOrFail(await initWordSession('w1'));
      expect(s.total, 1);
      expect(s.words.map((e) => e.id).toList(), ['w1']);
    });

    test('chưa học từ đích → PronunciationEmpty', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana'), v('w2', 'apple')],
        progress: {'w2': p('w2')},
      );
      expect(await initWordSession('w1'), isA<PronunciationEmpty>());
    });

    test('từ đích bị ẩn/không còn → PronunciationEmpty', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana', isActive: false)],
        progress: {'w1': p('w1')},
      );
      expect(await initWordSession('w1'), isA<PronunciationEmpty>());
    });

    test('từ đích cụm quá dài → PronunciationEmpty', () async {
      container = makeContainer(
        vocabs: [v('w1', 'one two three four')],
        progress: {'w1': p('w1')},
      );
      expect(await initWordSession('w1'), isA<PronunciationEmpty>());
    });

    test('chấm xong từ đích → Completed và sink nhận đúng một phiên pronunciation', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1', score: 60)},
      );
      activeOrFail(await initWordSession('w1'));
      final provider = pronunciationWordControllerProvider('w1');
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'banana',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await container.read(provider.notifier).startListening();
      container.read(provider.notifier).next();
      expect(container.read(provider).value, isA<PronunciationCompleted>());
      expect(sessionSink.accepted, hasLength(1));
      expect(sessionSink.accepted.single.sessionType, SessionType.pronunciation);
      expect(sessionSink.accepted.single.wordsStudied, 1);
    });
  });

  group('playSample', () {
    test('phát từ hiện tại; bỏ qua khi đang listening', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      final notifier = container.read(pp.notifier);

      notifier.playSample();
      expect(tts.spoken, ['banana']);

      speech.gate = Completer<SpeechRecognitionOutcome>();
      unawaited(notifier.startListening());
      await waitForStateOn(
        container,
        predicate: (s) =>
            s is PronunciationActive && s.phase == PronunciationPhase.listening,
      );
      notifier.playSample();
      expect(tts.spoken, ['banana']); // không phát mẫu trong lúc nghe

      speech.gate!.complete(
        const SpeechRecognitionOutcome.success(
          recognizedWords: 'banana',
          confidence: 0.9,
          hasConfidenceRating: true,
        ),
      );
      await waitForStateOn(
        container,
        predicate: (s) =>
            s is PronunciationActive && s.phase == PronunciationPhase.result,
      );
    });
  });

  group('cổng confidence', () {
    test('confidence thấp → retry(lowConfidence), ML Kit KHÔNG được gọi', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'banana',
        confidence: 0.4,
        hasConfidenceRating: true,
      );

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.retry);
      expect(s.retryReason, RetryReason.lowConfidence);
      expect(mlKit.calls, isEmpty);
    });

    test('confidence cao + en → result điểm 100 excellent', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'banana',
        confidence: 0.9,
        hasConfidenceRating: true,
      );

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.result);
      expect(s.attempt!.score, 100);
      expect(s.attempt!.tier, PronunciationTier.excellent);
      expect(s.languageUndetermined, isFalse);
      expect(mlKit.calls, ['banana']);
    });

    test('không rating (confidence null) → vẫn chấm', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'banana',
        confidence: null,
        hasConfidenceRating: false,
      );

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.result);
      expect(s.attempt!.score, 100);
    });
  });

  group('cổng ngôn ngữ ML Kit', () {
    test('vi → retry(notEnglish)', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      mlKit.code = 'vi';

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.retry);
      expect(s.retryReason, RetryReason.notEnglish);
    });

    test('und → vẫn chấm, languageUndetermined=true', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      mlKit.code = 'und';

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.result);
      expect(s.languageUndetermined, isTrue);
      expect(s.attempt, isNotNull);
    });

    test('ML Kit nhận chuỗi GỐC (chưa chuẩn hóa)', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'Banana!',
        confidence: 0.9,
        hasConfidenceRating: true,
      );

      await container.read(pp.notifier).startListening();

      expect(mlKit.calls, ['Banana!']);
      final s = activeOrFail(container.read(pp).value!);
      expect(s.attempt!.recognizedText, 'banana');
      expect(s.attempt!.score, 100);
    });

    test('ML Kit nhận chuỗi GỐC "Software software"; attempt cắt còn "software", 100, ignored 1', () async {
      container = makeContainer(
        vocabs: [v('w1', 'software')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'Software software',
        confidence: 0.9,
        hasConfidenceRating: true,
      );

      await container.read(pp.notifier).startListening();

      expect(mlKit.calls, ['Software software']);
      final s = activeOrFail(container.read(pp).value!);
      expect(s.attempt!.recognizedText, 'software');
      expect(s.attempt!.score, 100);
      expect(s.attempt!.ignoredWordCount, 1);
    });
  });

  group('outcome STT', () {
    test('NoSpeech → retry(noSpeech)', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const NoSpeechOutcome();

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.retry);
      expect(s.retryReason, RetryReason.noSpeech);
    });

    test('PermissionDenied → speechProblem(permissionDenied)', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const PermissionDeniedOutcome();

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.speechProblem);
      expect(s.speechProblemType, SpeechProblemType.permissionDenied);
    });

    test('Unavailable → speechProblem(unavailable)', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const UnavailableOutcome();

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.speechProblemType, SpeechProblemType.unavailable);
    });

    test('Unavailable(detail) → speechProblem(unavailable) với speechProblemMessage = detail', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const UnavailableOutcome(detail: 'listen timeout');

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.speechProblemType, SpeechProblemType.unavailable);
      expect(s.speechProblemMessage, 'listen timeout');
    });

    test('LocaleUnavailable → speechProblem(localeUnavailable)', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const LocaleUnavailableOutcome();

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.speechProblemType, SpeechProblemType.localeUnavailable);
    });

    test('Failure(message) → speechProblem(failure, message)', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.failure('error_network');

      await container.read(pp.notifier).startListening();

      final s = activeOrFail(container.read(pp).value!);
      expect(s.speechProblemType, SpeechProblemType.failure);
      expect(s.speechProblemMessage, 'error_network');
    });
  });

  group('hủy lượt nghe & chống đúp', () {
    test('cancelListening khi đang nghe → về ready; lượt mới không bị coi là đã hủy', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      final notifier = container.read(pp.notifier);

      speech.gate = Completer<SpeechRecognitionOutcome>();
      unawaited(notifier.startListening());
      await waitForStateOn(
        container,
        predicate: (s) =>
            s is PronunciationActive && s.phase == PronunciationPhase.listening,
      );

      await notifier.cancelListening();
      expect(speech.cancelCalls, 1);

      speech.gate!.complete(
        const SpeechRecognitionOutcome.success(
          recognizedWords: 'banana',
          confidence: 0.9,
          hasConfidenceRating: true,
        ),
      );
      await waitForStateOn(
        container,
        predicate: (s) =>
            s is PronunciationActive && s.phase == PronunciationPhase.ready,
      );
      var s = activeOrFail(container.read(pp).value!);
      expect(s.attempt, isNull);
      expect(s.retryReason, isNull);
      expect(s.languageUndetermined, isFalse);

      // Bấm nghe lại: lượt mới KHÔNG bị coi là đã hủy.
      speech.gate = Completer<SpeechRecognitionOutcome>();
      unawaited(notifier.startListening());
      await waitForStateOn(
        container,
        predicate: (s) =>
            s is PronunciationActive && s.phase == PronunciationPhase.listening,
      );
      speech.gate!.complete(
        const SpeechRecognitionOutcome.success(
          recognizedWords: 'banana',
          confidence: 0.9,
          hasConfidenceRating: true,
        ),
      );
      await waitForStateOn(
        container,
        predicate: (s) =>
            s is PronunciationActive && s.phase == PronunciationPhase.result,
      );
      s = activeOrFail(container.read(pp).value!);
      expect(s.attempt!.score, 100);
    });

    test('startListening hai lần liên tiếp → listenOnce chỉ được gọi một lần', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      final notifier = container.read(pp.notifier);

      speech.gate = Completer<SpeechRecognitionOutcome>();
      unawaited(notifier.startListening());
      unawaited(notifier.startListening());
      await waitForStateOn(
        container,
        predicate: (s) =>
            s is PronunciationActive && s.phase == PronunciationPhase.listening,
      );

      expect(speech.listenOnceCalls, 1);

      speech.gate!.complete(
        const SpeechRecognitionOutcome.success(
          recognizedWords: 'banana',
          confidence: 0.9,
          hasConfidenceRating: true,
        ),
      );
    });

    test('tts.stop() được gọi trước listenOnce', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();

      await container.read(pp.notifier).startListening();

      expect(
        events.indexOf('tts.stop'),
        lessThan(events.indexOf('speech.listen')),
      );
      expect(tts.stopCalls, 1);
    });
  });

  group('next / retry', () {
    test('retry() từ retry → về ready', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const NoSpeechOutcome();
      await container.read(pp.notifier).startListening();
      expect(
        activeOrFail(container.read(pp).value!).phase,
        PronunciationPhase.retry,
      );

      container.read(pp.notifier).retry();
      final s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.ready);
      expect(s.retryReason, isNull);
    });

    test('next() không có tác dụng khi chưa ở pha result', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();

      container.read(pp.notifier).next();
      final s = activeOrFail(container.read(pp).value!);
      expect(s.index, 0);
      expect(s.phase, PronunciationPhase.ready);
    });

    test('sau kết quả: next() → từ kế tiếp; hết danh sách → Completed', () async {
      container = makeContainer(
        vocabs: [
          v('w1', 'banana'),
          v('w2', 'apple'),
        ],
        progress: {
          'w1': p('w1', score: 50),
          'w2': p('w2', score: 60),
        },
      );
      await initSession();
      final notifier = container.read(pp.notifier);

      await notifier.startListening();
      var s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.result);
      expect(s.current.id, 'w1');

      notifier.next();
      s = activeOrFail(container.read(pp).value!);
      expect(s.index, 1);
      expect(s.current.id, 'w2');
      expect(s.phase, PronunciationPhase.ready);

      await notifier.startListening();
      s = activeOrFail(container.read(pp).value!);
      expect(s.phase, PronunciationPhase.result);
      expect(s.current.id, 'w2');

      notifier.next();
      expect(container.read(pp).value, isA<PronunciationCompleted>());
    });
  });

  group('P9-4: lưu điểm/XP/phiên pronunciation', () {
    test('một lượt chấm thành công lưu savePronunciation với bestScore không hạ kỷ lục + confidence đúng', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1', score: 60)},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'banana',
        confidence: 0.9,
        hasConfidenceRating: true,
      );

      await container.read(pp.notifier).startListening();

      expect(progressRepo.pronunciationSaved, hasLength(1));
      final saved = progressRepo.pronunciationSaved.single;
      expect(saved.wordId, 'w1');
      expect(saved.bestScore, 100.0); // max(100, 60) — không hạ kỷ lục
      expect(saved.confidence, 0.9);
    });

    test('điểm mới thấp hơn kỷ lục → vẫn lưu nhưng KHÔNG hạ kỷ lục', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1', score: 90)},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'zzz',
        confidence: 0.85,
        hasConfidenceRating: true,
      );

      await container.read(pp.notifier).startListening();

      expect(progressRepo.pronunciationSaved, hasLength(1));
      expect(progressRepo.pronunciationSaved.single.bestScore, 90.0);
    });

    test('lượt bị chặn confidence thấp → không tính, không lưu, không accept', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'banana',
        confidence: 0.4,
        hasConfidenceRating: true,
      );

      await container.read(pp.notifier).startListening();
      container.read(pp.notifier).exitEarly();

      expect(progressRepo.pronunciationSaved, isEmpty);
      expect(sessionSink.accepted, isEmpty);
    });

    test('hoàn tất danh sách → sink.accept đúng 1 lần với summary đúng', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana'), v('w2', 'apple')],
        progress: {
          'w1': p('w1', score: 60),
          'w2': p('w2', score: 50),
        },
      );
      await initSession();
      final notifier = container.read(pp.notifier);

      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'apple',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await notifier.startListening();
      notifier.next();

      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'banana',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await notifier.startListening();
      notifier.next();

      expect(container.read(pp).value, isA<PronunciationCompleted>());
      expect(sessionSink.accepted, hasLength(1));
      final summary = sessionSink.accepted.single;
      expect(summary.sessionType, SessionType.pronunciation);
      expect(summary.wordsStudied, 2);
      expect(summary.correctCount, 2);
      expect(summary.incorrectCount, 0);
      expect(summary.ratingCounts, isEmpty);
      // w2: 50 (fair, 0) → 100 (excellent, 15) = 15; w1: 60 (fair, 0) → 100 = 15.
      expect(summary.pronunciationXp, 30);
      expect(summary.bestPronunciationScore, 100);
      expect(summary.startedAt, _t0.toUtc());
    });

    test('exitEarly sau ≥1 từ đã chấm → accept 1 lần; sau đó không accept lần hai', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1', score: 60)},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'banana',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await container.read(pp.notifier).startListening();

      container.read(pp.notifier).exitEarly();
      expect(sessionSink.accepted, hasLength(1));
      expect(sessionSink.accepted.single.wordsStudied, 1);

      container.read(pp.notifier).exitEarly();
      expect(sessionSink.accepted, hasLength(1));
    });

    test('exitEarly khi chưa có từ nào chấm → không accept', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1')},
      );
      await initSession();
      container.read(pp.notifier).exitEarly();
      expect(sessionSink.accepted, isEmpty);
    });

    test('exitEarly sau Completed → không accept lần hai', () async {
      container = makeContainer(
        vocabs: [v('w1', 'banana')],
        progress: {'w1': p('w1', score: 60)},
      );
      await initSession();
      speech.outcome = const SpeechRecognitionOutcome.success(
        recognizedWords: 'banana',
        confidence: 0.9,
        hasConfidenceRating: true,
      );
      await container.read(pp.notifier).startListening();
      container.read(pp.notifier).next(); // → Completed + accept

      expect(container.read(pp).value, isA<PronunciationCompleted>());
      expect(sessionSink.accepted, hasLength(1));

      container.read(pp.notifier).exitEarly();
      expect(sessionSink.accepted, hasLength(1));
    });
  });
}
