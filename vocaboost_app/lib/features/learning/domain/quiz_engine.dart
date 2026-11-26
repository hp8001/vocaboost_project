import 'dart:math' as math;

import '../../../core/constants/quiz_constants.dart';
import '../../vocabulary/domain/vocabulary.dart';
import 'word_progress.dart';

/// Các chế độ kiểm tra (P7b). Lát này chỉ cài [multipleChoice]; khung dùng
/// chung cho cả 3 chế độ.
enum QuizMode { multipleChoice, fillBlank, listening }

/// Một câu hỏi kiểm tra: từ cần kiểm tra + danh sách đáp án (đã xáo trộn).
class QuizQuestion {
  const QuizQuestion({required this.vocab, required this.options});

  final Vocabulary vocab;

  /// Đáp án (đúng + nhiễu) đã được xáo trộn; câu MC luôn có đủ 4 đáp án.
  final List<Vocabulary> options;
}

/// Logic thuần của bài kiểm tra — thuần Dart, không import
/// Flutter/Firebase, có unit test.
abstract final class QuizEngine {
  QuizEngine._();

  /// Chọn kho từ của một phiên kiểm tra:
  /// - Chỉ từ đã học (có [WordProgress]) và còn hoạt động; bỏ qua bản ghi
  ///   mồ côi (từ ẩn/xóa — không có trong [activeVocabularies]).
  /// - Thứ tự: đến hạn (nextReviewDate ≤ now) trước → từ yếu (isWeak) →
  ///   ngẫu nhiên (nhóm còn lại, xáo trộn bằng [random]).
  /// - Tối đa [maxQuestions] từ.
  /// - Trả về rỗng khi tổng số từ đã học < [QuizConstants.minLearnedWordsForQuiz].
  static List<Vocabulary> selectQuizPool({
    required List<WordProgress> progress,
    required List<Vocabulary> activeVocabularies,
    required DateTime now,
    required math.Random random,
    int maxQuestions = QuizConstants.maxQuestionsPerSession,
  }) {
    final utcNow = now.toUtc();
    final vocabById = {for (final v in activeVocabularies) v.id: v};

    final learned = <(Vocabulary, WordProgress)>[];
    for (final p in progress) {
      final v = vocabById[p.wordId];
      if (v == null) continue; // bỏ qua bản ghi mồ côi
      learned.add((v, p));
    }
    if (learned.length < QuizConstants.minLearnedWordsForQuiz) {
      return const [];
    }

    int compare((Vocabulary, WordProgress) a, (Vocabulary, WordProgress) b) {
      final byDate = a.$2.nextReviewDate.compareTo(b.$2.nextReviewDate);
      if (byDate != 0) return byDate;
      return a.$1.id.compareTo(b.$1.id);
    }

    final due = <(Vocabulary, WordProgress)>[];
    final weak = <(Vocabulary, WordProgress)>[];
    final rest = <(Vocabulary, WordProgress)>[];
    for (final entry in learned) {
      final p = entry.$2;
      if (!p.nextReviewDate.isAfter(utcNow)) {
        due.add(entry);
      } else if (p.isWeak) {
        weak.add(entry);
      } else {
        rest.add(entry);
      }
    }
    due.sort(compare);
    weak.sort(compare);
    rest.shuffle(random);

    final ordered = <(Vocabulary, WordProgress)>[...due, ...weak, ...rest];
    return ordered.take(maxQuestions).map((e) => e.$1).toList();
  }

  /// Dựng 4 đáp án cho một câu Trắc nghiệm:
  /// - 3 nhiễu lấy từ từ active cùng chủ đề; chủ đề không đủ thì lấy thêm từ
  ///   chủ đề khác.
  /// - Loại từ có meaning trùng đáp án đúng (không phân biệt hoa thường).
  /// - Xáo trộn danh sách ứng viên (cùng chủ đề và khác chủ đề) trước khi
  ///   chọn nhiễu, rồi xáo trộn đáp án bằng [random] (inject được để test
  ///   xác định).
  /// - Trả về null nếu không đủ [distractorCount] nhiễu phân biệt (không tạo
  ///   được câu hỏi hợp lệ).
  static List<Vocabulary>? buildMultipleChoiceOptions({
    required Vocabulary correct,
    required List<Vocabulary> allActive,
    required math.Random random,
    int distractorCount = QuizConstants.distractorCount,
  }) {
    final lowerCorrectMeaning = correct.meaning.toLowerCase();
    final candidates = allActive
        .where((v) =>
            v.id != correct.id && v.meaning.toLowerCase() != lowerCorrectMeaning)
        .toList();

    final sameTopic = candidates
        .where((v) => v.topicId == correct.topicId)
        .toList()
      ..shuffle(random);
    final otherTopics = candidates
        .where((v) => v.topicId != correct.topicId)
        .toList()
      ..shuffle(random);

    final distractors = <Vocabulary>[...sameTopic.take(distractorCount)];
    if (distractors.length < distractorCount) {
      distractors.addAll(otherTopics.take(distractorCount - distractors.length));
    }
    if (distractors.length < distractorCount) return null;

    final options = <Vocabulary>[correct, ...distractors]..shuffle(random);
    return options;
  }

  /// Dựng danh sách câu hỏi Trắc nghiệm từ [pool]; bỏ qua từ không tạo đủ
  /// nhiễu (không có câu hỏi — [QuizQuestion.options] đủ 4 đáp án).
  static List<QuizQuestion> buildMultipleChoiceQuestions({
    required List<Vocabulary> pool,
    required List<Vocabulary> allActive,
    required math.Random random,
  }) {
    final questions = <QuizQuestion>[];
    for (final v in pool) {
      final options = buildMultipleChoiceOptions(
        correct: v,
        allActive: allActive,
        random: random,
      );
      if (options == null) continue;
      questions.add(QuizQuestion(vocab: v, options: options));
    }
    return questions;
  }

  /// [optionIndex] có phải là đáp án đúng của [question] không.
  static bool isCorrectAnswer(QuizQuestion question, int optionIndex) =>
      question.options[optionIndex].id == question.vocab.id;

  /// Quy tắc chấm + cập nhật FSRS của bài kiểm tra (P2 sau entry 38):
  /// - Sai → luôn Again (1) và luôn applyReview (kể cả từ chưa đến hạn).
  /// - Đúng → mọi chế độ (MC, Fill/Listening): Good (3).
  ///   (Quyết định P2: Hard cho mỗi câu MC đúng làm difficulty leo dần và
  ///   gắn isWeak sai cho người luôn trả lời đúng — xem entry 38.)
  /// - Chỉ applyReview khi từ ĐẾN HẠN ([isDue]) hoặc trả lời SAI; đúng mà
  ///   chưa đến hạn chỉ tính điểm phiên, không đổi lịch.
  static ({int rating, bool applyFsrs}) decideReview({
    required bool isCorrect,
    required bool isDue,
    required QuizMode mode,
  }) {
    final rating = isCorrect
        ? (mode == QuizMode.multipleChoice
            ? QuizConstants.mcCorrectRating
            : QuizConstants.fillListenCorrectRating)
        : QuizConstants.wrongRating;
    return (rating: rating, applyFsrs: isDue || !isCorrect);
  }
}
