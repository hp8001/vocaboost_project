import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/quiz_constants.dart';
import 'package:vocaboost_app/features/learning/domain/quiz_engine.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

Vocabulary v({
  required String id,
  String word = 'w',
  String meaning = 'nghĩa',
  String topicId = 't1',
  bool isActive = true,
}) =>
    Vocabulary(
      id: id,
      word: word,
      meaning: meaning,
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: isActive,
    );

WordProgress p({
  required String wordId,
  required DateTime nextReviewDate,
  bool isWeak = false,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: 't1',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: nextReviewDate,
      lastReviewDate: nextReviewDate.subtract(const Duration(days: 1)),
      totalReviews: 3,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: isWeak,
      lastPronunciationConfidence: 0.9,
    );

void main() {
  final now = DateTime.utc(2026, 11, 20, 8, 0);
  final earlier = DateTime.utc(2026, 11, 18, 8, 0);
  final later = DateTime.utc(2026, 11, 19, 8, 0);
  final future = DateTime.utc(2026, 11, 22, 8, 0);

  group('QuizEngine.selectQuizPool', () {
    test('thứ tự: đến hạn (sắp theo ngày) → yếu → ngẫu nhiên; bỏ mồ côi', () {
      final active = [
        v(id: 'a', meaning: 'a'),
        v(id: 'b', meaning: 'b'),
        v(id: 'c', meaning: 'c'),
        v(id: 'd', meaning: 'd'),
        v(id: 'e', meaning: 'e'),
      ];
      final progress = [
        p(wordId: 'a', nextReviewDate: later),
        p(wordId: 'b', nextReviewDate: earlier),
        p(wordId: 'c', nextReviewDate: future, isWeak: true),
        p(wordId: 'd', nextReviewDate: future),
        p(wordId: 'e', nextReviewDate: future),
        p(wordId: 'zz', nextReviewDate: earlier), // mồ côi
      ];

      final pool = QuizEngine.selectQuizPool(
        progress: progress,
        activeVocabularies: active,
        now: now,
        random: math.Random(42),
      );

      final ids = pool.map((x) => x.id).toList();
      expect(ids.sublist(0, 3), ['b', 'a', 'c']);
      expect(ids.sublist(3).toSet(), {'d', 'e'});
      expect(ids, isNot(contains('zz')));
      expect(pool.length, 5);
    });

    test('nextReviewDate == now vẫn tính là đến hạn', () {
      final active = [v(id: 'a'), v(id: 'b'), v(id: 'c'), v(id: 'd')];
      final progress = [
        p(wordId: 'a', nextReviewDate: now),
        p(wordId: 'b', nextReviewDate: future),
        p(wordId: 'c', nextReviewDate: future),
        p(wordId: 'd', nextReviewDate: future),
      ];
      final pool = QuizEngine.selectQuizPool(
        progress: progress,
        activeVocabularies: active,
        now: now,
        random: math.Random(1),
      );
      expect(pool.first.id, 'a');
    });

    test('cắt tối đa maxQuestions', () {
      final active = [
        v(id: 'a'),
        v(id: 'b'),
        v(id: 'c'),
        v(id: 'd'),
        v(id: 'e'),
      ];
      final progress = [
        for (final w in ['a', 'b', 'c', 'd', 'e'])
          p(wordId: w, nextReviewDate: earlier),
      ];
      final pool = QuizEngine.selectQuizPool(
        progress: progress,
        activeVocabularies: active,
        now: now,
        random: math.Random(1),
        maxQuestions: 2,
      );
      expect(pool.length, 2);
    });

    test('cùng seed cho kết quả xác định (nhóm ngẫu nhiên)', () {
      final active = [v(id: 'a'), v(id: 'b'), v(id: 'c'), v(id: 'd')];
      final progress = [
        for (final w in ['a', 'b', 'c', 'd'])
          p(wordId: w, nextReviewDate: future),
      ];
      final first = QuizEngine.selectQuizPool(
        progress: progress,
        activeVocabularies: active,
        now: now,
        random: math.Random(7),
      );
      final second = QuizEngine.selectQuizPool(
        progress: progress,
        activeVocabularies: active,
        now: now,
        random: math.Random(7),
      );
      expect(first.map((x) => x.id).toList(), second.map((x) => x.id).toList());
    });

    test('dưới 4 từ đã học → rỗng (Empty)', () {
      final active = [v(id: 'a'), v(id: 'b'), v(id: 'c')];
      final progress = [
        for (final w in ['a', 'b', 'c'])
          p(wordId: w, nextReviewDate: earlier),
      ];
      final pool = QuizEngine.selectQuizPool(
        progress: progress,
        activeVocabularies: active,
        now: now,
        random: math.Random(1),
      );
      expect(pool, isEmpty);
    });
  });

  group('QuizEngine.buildMultipleChoiceOptions', () {
    test('ưu tiên nhiễu cùng chủ đề khi đủ', () {
      final correct = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      final allActive = [
        correct,
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'w2', meaning: 'chị gái', topicId: 't1'),
        v(id: 'w3', meaning: 'bà', topicId: 't1'),
        v(id: 'w4', meaning: 'công việc', topicId: 't2'),
      ];
      final options = QuizEngine.buildMultipleChoiceOptions(
        correct: correct,
        allActive: allActive,
        random: math.Random(42),
      );
      expect(options, isNotNull);
      final ids = options!.map((o) => o.id).toSet();
      expect(ids, {'w0', 'w1', 'w2', 'w3'});
      expect(ids, isNot(contains('w4')));
      expect(options.length, QuizConstants.distractorCount + 1);
    });

    test('chủ đề không đủ → fallback lấy từ chủ đề khác', () {
      final correct = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      final allActive = [
        correct,
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'w4', meaning: 'công việc', topicId: 't2'),
        v(id: 'w5', meaning: 'trường học', topicId: 't2'),
      ];
      final options = QuizEngine.buildMultipleChoiceOptions(
        correct: correct,
        allActive: allActive,
        random: math.Random(42),
      );
      expect(options, isNotNull);
      final ids = options!.map((o) => o.id).toSet();
      expect(ids, {'w0', 'w1', 'w4', 'w5'});
    });

    test('loại nhiễu trùng nghĩa với đáp án đúng (không phân biệt hoa thường)',
        () {
      final correct = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      final allActive = [
        correct,
        v(id: 'wdup', meaning: 'Mẹ', topicId: 't1'), // trùng nghĩa (hoa)
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'w2', meaning: 'chị gái', topicId: 't1'),
        v(id: 'w3', meaning: 'bà', topicId: 't1'),
      ];
      final options = QuizEngine.buildMultipleChoiceOptions(
        correct: correct,
        allActive: allActive,
        random: math.Random(42),
      );
      expect(options, isNotNull);
      final ids = options!.map((o) => o.id).toSet();
      expect(ids, isNot(contains('wdup')));
      expect(ids, {'w0', 'w1', 'w2', 'w3'});
    });

    test('không đủ 3 nhiễu phân biệt → null (không tạo được câu hỏi)', () {
      final correct = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      final allActive = [
        correct,
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'w2', meaning: 'Mẹ', topicId: 't1'), // trùng nghĩa
      ];
      final options = QuizEngine.buildMultipleChoiceOptions(
        correct: correct,
        allActive: allActive,
        random: math.Random(42),
      );
      expect(options, isNull);
    });

    test('cùng seed cho thứ tự đáp án xác định', () {
      final correct = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      final allActive = [
        correct,
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'w2', meaning: 'chị gái', topicId: 't1'),
        v(id: 'w3', meaning: 'bà', topicId: 't1'),
      ];
      final a = QuizEngine.buildMultipleChoiceOptions(
        correct: correct,
        allActive: allActive,
        random: math.Random(9),
      );
      final b = QuizEngine.buildMultipleChoiceOptions(
        correct: correct,
        allActive: allActive,
        random: math.Random(9),
      );
      expect(a!.map((o) => o.id).toList(), b!.map((o) => o.id).toList());
    });

    test('cùng seed → cùng kết quả (kể cả chọn nhiễu sau khi xáo trộn)', () {
      final correct = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      final allActive = [
        correct,
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'w2', meaning: 'chị gái', topicId: 't1'),
        v(id: 'w3', meaning: 'bà', topicId: 't1'),
        v(id: 'w4', meaning: 'ông', topicId: 't1'),
        v(id: 'w5', meaning: 'em trai', topicId: 't1'),
        v(id: 'w6', meaning: 'em gái', topicId: 't1'),
        v(id: 'w7', meaning: 'cậu', topicId: 't1'),
      ];
      final a = QuizEngine.buildMultipleChoiceOptions(
        correct: correct,
        allActive: allActive,
        random: math.Random(11),
      );
      final b = QuizEngine.buildMultipleChoiceOptions(
        correct: correct,
        allActive: allActive,
        random: math.Random(11),
      );
      expect(a!.map((o) => o.id).toList(), b!.map((o) => o.id).toList());
    });

    test('hai seed khác nhau → ít nhất một tập nhiễu khác nhau', () {
      final correct = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      final allActive = [
        correct,
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'w2', meaning: 'chị gái', topicId: 't1'),
        v(id: 'w3', meaning: 'bà', topicId: 't1'),
        v(id: 'w4', meaning: 'ông', topicId: 't1'),
        v(id: 'w5', meaning: 'em trai', topicId: 't1'),
        v(id: 'w6', meaning: 'em gái', topicId: 't1'),
        v(id: 'w7', meaning: 'cậu', topicId: 't1'),
      ];
      // Thử nhiều seed; khẳng định tồn tại ≥ 2 tập nhiễu khác nhau
      // (seed được chọn qua thử nghiệm — không phụ thuộc cặp cụ thể).
      final distractorSets = <Set<String>>{};
      for (final s in [1, 2, 3, 4, 5, 6, 7, 8]) {
        final options = QuizEngine.buildMultipleChoiceOptions(
          correct: correct,
          allActive: allActive,
          random: math.Random(s),
        )!;
        distractorSets.add(options
            .where((o) => o.id != correct.id)
            .map((o) => o.id)
            .toSet());
      }
      expect(distractorSets.length, greaterThan(1));
    });

    test('vẫn ưu tiên cùng chủ đề khi đủ (dù xáo trộn)', () {
      final correct = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      final allActive = [
        correct,
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'w2', meaning: 'chị gái', topicId: 't1'),
        v(id: 'w3', meaning: 'bà', topicId: 't1'),
        v(id: 'w4', meaning: 'ông', topicId: 't1'),
        v(id: 'x1', meaning: 'công việc', topicId: 't2'),
        v(id: 'x2', meaning: 'trường học', topicId: 't2'),
        v(id: 'x3', meaning: 'sách', topicId: 't2'),
      ];
      final byId = {for (final w in allActive) w.id: w};
      for (final s in [1, 2, 3, 4, 5]) {
        final options = QuizEngine.buildMultipleChoiceOptions(
          correct: correct,
          allActive: allActive,
          random: math.Random(s),
        )!;
        final distractors = options.where((o) => o.id != correct.id).toList();
        expect(distractors.length, QuizConstants.distractorCount);
        for (final d in distractors) {
          expect(byId[d.id]!.topicId, 't1');
        }
      }
    });

    test('thiếu cùng chủ đề → vẫn fallback lấy từ chủ đề khác', () {
      final correct = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      final allActive = [
        correct,
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'x1', meaning: 'công việc', topicId: 't2'),
        v(id: 'x2', meaning: 'trường học', topicId: 't2'),
        v(id: 'x3', meaning: 'sách', topicId: 't2'),
        v(id: 'x4', meaning: 'bút', topicId: 't2'),
        v(id: 'x5', meaning: 'ghế', topicId: 't2'),
      ];
      final byId = {for (final w in allActive) w.id: w};
      for (final s in [1, 2, 3, 4, 5]) {
        final options = QuizEngine.buildMultipleChoiceOptions(
          correct: correct,
          allActive: allActive,
          random: math.Random(s),
        )!;
        final distractors = options.where((o) => o.id != correct.id).toList();
        expect(distractors.length, QuizConstants.distractorCount);
        // Cùng chủ đề được ưu tiên (w1) — vẫn có mặt.
        expect(distractors.map((o) => o.id), contains('w1'));
        // Fallback lấp đủ số thiếu từ chủ đề khác.
        final otherCount =
            distractors.where((o) => byId[o.id]!.topicId == 't2').length;
        expect(otherCount, QuizConstants.distractorCount - 1);
      }
    });
  });

  group('QuizEngine.buildMultipleChoiceQuestions & isCorrectAnswer', () {
    test('bỏ qua từ thiếu nhiễu; câu hỏi luôn đủ 4 đáp án', () {
      final feasible = v(id: 'w0', meaning: 'mẹ', topicId: 't1');
      // wX trùng nghĩa với w1 → chỉ còn 2 ứng viên khác nghĩa → không đủ nhiễu.
      final infeasible = v(id: 'wX', meaning: 'bố', topicId: 't9');
      final allActive = [
        feasible,
        infeasible,
        v(id: 'w1', meaning: 'bố', topicId: 't1'),
        v(id: 'w2', meaning: 'chị gái', topicId: 't1'),
      ];
      final questions = QuizEngine.buildMultipleChoiceQuestions(
        pool: [feasible, infeasible],
        allActive: allActive,
        random: math.Random(42),
      );
      expect(questions.length, 1);
      expect(questions.single.vocab.id, 'w0');
      expect(questions.single.options.length, 4);

      final correctIndex =
          questions.single.options.indexWhere((o) => o.id == questions.single.vocab.id);
      expect(correctIndex, isNot(-1));
      expect(QuizEngine.isCorrectAnswer(questions.single, correctIndex), isTrue);
      for (var i = 0; i < questions.single.options.length; i++) {
        if (i != correctIndex) {
          expect(QuizEngine.isCorrectAnswer(questions.single, i), isFalse);
        }
      }
    });
  });
}
