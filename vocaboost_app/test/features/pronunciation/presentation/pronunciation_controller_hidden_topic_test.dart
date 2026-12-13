import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/services/ml_kit_language_detection_service.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/pronunciation/data/speech_to_text_service.dart';
import 'package:vocaboost_app/features/pronunciation/presentation/providers/pronunciation_providers.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_pronunciation_services.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Vocabulary v(String id, String word, String topicId) => Vocabulary(
      id: id,
      word: word,
      meaning: 'nghĩa',
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: true,
    );

WordProgress p(String wordId, String topicId) => WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 12, 3, 8, 0),
      lastReviewDate: DateTime.utc(2026, 12, 2, 8, 0),
      totalReviews: 3,
      correctReviews: 2,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80,
      isWeak: false,
    );

void main() {
  final t0 = DateTime.utc(2026, 12, 4, 8, 0);

  late ProviderContainer container;
  late FakeProgressRepository progressRepo;
  late FakeVocabularyRepository vocabRepo;
  late FakeTopicRepository topicRepo;
  late FakeStudySessionSink sessionSink;

  ProviderContainer makeContainer({
    List<Vocabulary>? vocabs,
    Map<String, WordProgress>? progress,
    List<Topic>? topics,
    Object? topicError,
  }) {
    final all = vocabs ??
        [
          v('w1', 'banana', 'family'),
          v('w2', 'apple', 'travel'),
        ];
    vocabRepo = FakeVocabularyRepository(vocabularies: all);
    progressRepo = FakeProgressRepository(progressByWord: progress ?? {});
    topicRepo = FakeTopicRepository(
      topics: topics ?? topicsForVocabs(all),
      errorToThrow: topicError,
    );
    sessionSink = FakeStudySessionSink();
    return ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        vocabularyRepositoryProvider.overrideWithValue(vocabRepo),
        progressRepositoryProvider.overrideWithValue(progressRepo),
        topicRepositoryProvider.overrideWithValue(topicRepo),
        nowProvider.overrideWithValue(() => t0),
        quizRandomProvider.overrideWithValue(math.Random(42)),
        ttsServiceProvider.overrideWithValue(RecordingTtsService(<String>[])),
        speechRecognitionServiceProvider.overrideWithValue(
          GatedSpeechRecognitionService(<String>[]),
        ),
        mlKitLanguageDetectionServiceProvider.overrideWithValue(
          FakeMlKitLanguageDetectionService(),
        ),
        studySessionSinkProvider.overrideWithValue(sessionSink),
      ],
    );
  }

  Future<PronunciationState> initSession(ProviderContainer c) async {
    final sub = c.listen(pronunciationControllerProvider, (_, _) {});
    addTearDown(sub.close);
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = c.read(pronunciationControllerProvider).value;
      if (state != null && state is! PronunciationLoading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ trạng thái quá lâu.');
  }

  group('PronunciationController — lọc chủ đề ẩn (P12-3)', () {
    test('từ của chủ đề ẩn KHÔNG xuất hiện trong phiên luyện', () async {
      container = makeContainer(
        progress: {
          'w1': p('w1', 'family'),
          'w2': p('w2', 'travel'),
        },
        topics: [makeTopic(id: 'family')], // travel ẩn
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<PronunciationActive>());
      expect((s as PronunciationActive).words.map((e) => e.id).toList(),
          ['w1']);
      expect(topicRepo.fetchActiveTopicsCalls, 1);
    });

    test('chủ đề được bật lại thì từ xuất hiện', () async {
      container = makeContainer(
        progress: {
          'w1': p('w1', 'family'),
          'w2': p('w2', 'travel'),
        },
        topics: topicsForVocabs([
          v('w1', 'banana', 'family'),
          v('w2', 'apple', 'travel'),
        ]),
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<PronunciationActive>());
      expect((s as PronunciationActive).words, hasLength(2));
    });

    test('tất cả từ đã học thuộc chủ đề ẩn → PronunciationEmpty (không lỗi)',
        () async {
      container = makeContainer(
        progress: {'w2': p('w2', 'travel')},
        topics: [makeTopic(id: 'family')],
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<PronunciationEmpty>());
    });

    test('lỗi đọc chủ đề → PronunciationError', () async {
      container = makeContainer(
        progress: {'w1': p('w1', 'family')},
        topicError: Exception('boom'),
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<PronunciationError>());
    });

    test('mở lại phiên đọc topics active mới (tăng qua mỗi lần build)', () async {
      container = makeContainer(
        progress: {'w1': p('w1', 'family')},
      );
      addTearDown(container.dispose);
      await initSession(container);
      expect(topicRepo.fetchActiveTopicsCalls, 1);

      container.invalidate(pronunciationControllerProvider);
      await initSession(container);
      expect(topicRepo.fetchActiveTopicsCalls, 2);
    });
  });
}
