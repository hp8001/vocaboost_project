/// Chấm một lượt phát âm và đóng gói kết quả (thuần Dart).
///
/// Nguồn sự thật: plan v33 > pronunciation_flow.step7–step10,
/// stt_normalization.scoring_formula.
library;

import '../../../core/utils/normalize_text.dart';
import 'pronunciation_highlight.dart';
import 'pronunciation_score.dart';

/// Kết quả chấm một lượt phát âm — bất biến.
class ScoredAttempt {
  const ScoredAttempt({
    required this.recognizedText,
    required this.targetText,
    required this.score,
    required this.tier,
    required this.highlights,
    this.ignoredWordCount = 0,
  });

  /// Chuỗi STT đã qua normalizeForScoring.
  final String recognizedText;

  /// Từ đích đã qua normalizeForScoring.
  final String targetText;

  /// Điểm đã làm tròn (0–100).
  final int score;

  /// Phân loại theo [score] (điểm ĐÃ làm tròn).
  final PronunciationTier tier;

  /// Highlight khác biệt ký tự (thứ tự trái → phải).
  final List<CharHighlight> highlights;

  /// Số từ nhận dạng đã bị bỏ khi chỉ chấm N từ đầu (N = số từ của từ đích,
  /// tối thiểu 1). 0 khi không cắt gì.
  final int ignoredWordCount;
}

/// Chấm một lượt phát âm.
///
/// Quy trình: chuẩn hóa hai chuỗi bằng normalizeForScoring → cắt chuỗi nhận
/// dạng còn N từ đầu (N = số từ của từ đích, tối thiểu 1) → tính điểm thô
/// (calcPronunciationScore, không làm tròn) → làm tròn → phân loại tier theo
/// điểm ĐÃ làm tròn → dựng highlight.
///
/// CHÚ THÍCH: tier (và XP sau này ở P9-4) được tính theo điểm ĐÃ làm tròn để
/// điểm số hiển thị và mức khớp luôn khớp nhau (ví dụ điểm thô 89.5 làm tròn
/// thành chín mươi và xếp loại Xuất sắc). Hàm này KHÔNG chứa cổng confidence/
/// ngôn ngữ — controller điều phối các cổng đúng thứ tự trước khi gọi.
ScoredAttempt scorePronunciationAttempt({
  required String target,
  required String recognizedWords,
}) {
  final normalizedTarget = normalizeForScoring(target);
  final normalizedRecognized = normalizeForScoring(recognizedWords);

  // P9-3g: chỉ chấm N từ đầu của kết quả nhận dạng (N = số từ của từ đích,
  // tối thiểu 1). Các từ nhận dạng thừa được bỏ qua — ghi nhận số lượng để
  // hiển thị ghi chú và log.
  final targetWords =
      normalizedTarget.split(' ').where((w) => w.isNotEmpty).toList();
  final n = targetWords.isEmpty ? 1 : targetWords.length;
  final recognizedWordList =
      normalizedRecognized.split(' ').where((w) => w.isNotEmpty).toList();
  final keptWords = recognizedWordList.length <= n
      ? recognizedWordList
      : recognizedWordList.sublist(0, n);
  final ignoredWordCount = recognizedWordList.length - keptWords.length;
  final scoredRecognized = keptWords.join(' ');

  final rawScore = calcPronunciationScore(scoredRecognized, normalizedTarget);
  final roundedScore = rawScore.round();

  return ScoredAttempt(
    recognizedText: scoredRecognized,
    targetText: normalizedTarget,
    score: roundedScore,
    tier: tierForScore(roundedScore.toDouble()),
    highlights: highlightPronunciationDifferences(
      scoredRecognized,
      normalizedTarget,
    ),
    ignoredWordCount: ignoredWordCount,
  );
}
