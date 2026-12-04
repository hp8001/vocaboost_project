/// Chấm điểm phát âm từ hai chuỗi ĐÃ CHUẨN HÓA (thuần Dart).
///
/// Nguồn sự thật: plan v33 > stt_normalization.scoring_formula,
/// pronunciation_flow.step8/step9/step11.
library;

import '../../../core/constants/pronunciation_constants.dart';
import '../../../core/utils/levenshtein.dart';

/// Tính điểm phát âm giữa chuỗi STT và từ đích (cả hai đã qua normalizeForScoring).
///
/// Công thức (plan v33 > stt_normalization.scoring_formula):
///   max = max(length(normalizedStt), length(normalizedTarget))
///   score = (max - levenshteinDistance) * 100 / max
/// kẹp về 0.0–100.0; max == 0 (cả hai rỗng) → 0.0.
/// KHÔNG làm tròn — số thực gốc được giữ nguyên.
double calcPronunciationScore(String normalizedStt, String normalizedTarget) {
  final maxLength = normalizedStt.length > normalizedTarget.length
      ? normalizedStt.length
      : normalizedTarget.length;
  if (maxLength == 0) return 0.0;

  final dist = levenshteinDistance(normalizedStt, normalizedTarget);
  final score = (maxLength - dist) * 100 / maxLength;
  return score.clamp(0.0, 100.0);
}

/// Phân loại mức phát âm theo điểm.
///
/// So trên giá trị CHƯA làm tròn (vd. 89.9 là good, không phải excellent).
/// Mốc theo plan v33 > pronunciation_flow.step9:
///   excellent: chín mươi → một trăm
///   good: bảy mươi → tám mươi chín
///   fair: năm mươi → sáu mươi chín
///   needsWork: dưới năm mươi
enum PronunciationTier { excellent, good, fair, needsWork }

/// Chuyển điểm → [PronunciationTier].
PronunciationTier tierForScore(double score) {
  if (score >= PronunciationConstants.excellentMinScore) {
    return PronunciationTier.excellent;
  }
  if (score >= PronunciationConstants.goodMinScore) {
    return PronunciationTier.good;
  }
  if (score >= PronunciationConstants.fairMinScore) {
    return PronunciationTier.fair;
  }
  return PronunciationTier.needsWork;
}

/// XP theo tier (plan step9/step11): excellent = PronunciationConstants.excellentXp,
/// good = PronunciationConstants.goodXp, fair/needsWork = không XP.
int xpForTier(PronunciationTier tier) {
  switch (tier) {
    case PronunciationTier.excellent:
      return PronunciationConstants.excellentXp;
    case PronunciationTier.good:
      return PronunciationConstants.goodXp;
    case PronunciationTier.fair:
    case PronunciationTier.needsWork:
      return 0;
  }
}
