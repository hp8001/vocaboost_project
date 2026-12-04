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
}

/// Chấm một lượt phát âm.
///
/// Quy trình: chuẩn hóa hai chuỗi bằng normalizeForScoring → tính điểm thô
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

  final rawScore = calcPronunciationScore(normalizedRecognized, normalizedTarget);
  final roundedScore = rawScore.round();

  return ScoredAttempt(
    recognizedText: normalizedRecognized,
    targetText: normalizedTarget,
    score: roundedScore,
    tier: tierForScore(roundedScore.toDouble()),
    highlights: highlightPronunciationDifferences(
      normalizedRecognized,
      normalizedTarget,
    ),
  );
}
