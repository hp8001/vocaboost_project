import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/quiz_engine.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Vocabulary vocab({
  required String id,
  required String meaning,
  String topicId = 'family',
}) =>
    Vocabulary(
      id: id,
      word: id,
      meaning: meaning,
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: true,
    );

WordProgress makeProgress(String wordId, String topicId) => WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 3,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: false,
    );

List<Vocabulary> familyAndTravelWords() => [
      vocab(id: 'w1', meaning: 'mẹ'),
      vocab(id: 'w2', meaning: 'bố'),
      vocab(id: 'w3', meaning: 'chị gái'),
      vocab(id: 'w4', meaning: 'bà'),
      vocab(id: 't1', meaning: 'du lịch', topicId: 'travel'),
    ];

void main() {
  final t0 = DateTime.utc(2026, 11, 20, 8, 0);

  final qp = quizControllerProvider(QuizMode.multipleChoice);

  late ProviderContainer container;
  late FakeVocabularyRepository vocabRepo;
  late FakeProgressRepository progressRepo;
  late FakeTopicRepository topicRepo;
  late FakeStudySessionSink sink;

  ProviderContainer makeContainer({
    List<Vocabulary>? vocabs,
    Map<String, WordProgress>? progress,
    List<Topic>? topics,
    Object? topicError,
  }) {
    final all = vocabs ?? familyAndTravelWords();
    vocabRepo = FakeVocabularyRepository(vocabularies: all);
    progressRepo = FakeProgressRepository(progressByWord: progress ?? {});
    topicRepo = FakeTopicRepository(
      topics: topics ?? topicsForVocabs(all),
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

  Future<QuizState> initSession(ProviderContainer c) async {
    final sub = c.listen(qp, (_, _) {});
    addTearDown(sub.close);
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (DateTime.now().isBefore(deadline)) {
      final state = c.read(qp).value;
      if (state != null && state is! QuizLoading) return state;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Chờ trạng thái quá lâu.');
  }

  Map<String, WordProgress> allProgress(List<Vocabulary> vocabs) =>
      {for (final v in vocabs) v.id: makeProgress(v.id, v.topicId)};

  group('QuizController — lọc chủ đề ẩn (P12-3)', () {
    test('từ chủ đề ẩn không vào câu hỏi lẫn đáp án nhiễu', () async {
      container = makeContainer(
        progress: allProgress(familyAndTravelWords()),
        topics: [makeTopic(id: 'family')], // travel không thuộc danh sách topics active
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<QuizActive>());
      final active = s as QuizActive;
      // Chỉ còn 4 từ family visible → đủ 4 câu, không câu nào chứa t1.
      expect(active.total, 4);
      for (final q in active.questions) {
        expect(q.vocab.id, isNot('t1'));
        expect(q.options.map((o) => o.id), isNot(contains('t1')));
      }
      expect(topicRepo.fetchActiveTopicsCalls, 1);
    });

    test('chủ đề được bật lại thì từ chủ đề đó xuất hiện', () async {
      container = makeContainer(
        progress: allProgress(familyAndTravelWords()),
        topics: topicsForVocabs(familyAndTravelWords()),
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<QuizActive>());
      expect((s as QuizActive).total, 5);
    });

    test('tất cả từ đã học thuộc chủ đề ẩn → QuizEmpty (không lỗi)', () async {
      container = makeContainer(
        progress: {'t1': makeProgress('t1', 'travel')},
        topics: [makeTopic(id: 'family')],
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<QuizEmpty>());
    });

    test('lỗi đọc chủ đề → QuizError', () async {
      container = makeContainer(
        progress: allProgress(familyAndTravelWords()),
        topicError: Exception('boom'),
      );
      addTearDown(container.dispose);
      final s = await initSession(container);
      expect(s, isA<QuizError>());
    });

    test('mở lại phiên đọc topics active mới (tăng qua mỗi lần build)', () async {
      container = makeContainer(
        progress: allProgress(familyAndTravelWords()),
      );
      addTearDown(container.dispose);
      await initSession(container);
      expect(topicRepo.fetchActiveTopicsCalls, 1);

      container.invalidate(qp);
      await initSession(container);
      expect(topicRepo.fetchActiveTopicsCalls, 2);
    });
  });
}
