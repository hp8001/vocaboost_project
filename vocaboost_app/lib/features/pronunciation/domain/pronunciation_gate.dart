/// Các cổng kiểm tra trước khi chấm điểm phát âm (thuần Dart).
///
/// Nguồn sự thật: plan v33 > pronunciation_flow.step3_confidence_gate,
/// step4_ml_kit, tech_stack.ai_ml.confidence_gate.
library;

import '../../../core/constants/pronunciation_constants.dart';

/// Kết quả cổng confidence (step3_confidence_gate).
enum ConfidenceGateResult {
  /// hasConfidenceRating == true và confidence < ngưỡng → từ chối chấm.
  rejectLowConfidence,

  /// hasConfidenceRating == true và confidence ≥ ngưỡng → cho qua, có rating.
  passWithRating,

  /// Thiết bị không hỗ trợ confidence rating → bỏ qua cổng, cho qua.
  passNoRating,
}

/// Đánh giá cổng confidence của kết quả STT.
///
/// - [hasConfidenceRating] == true && [confidence] < [threshold] → reject.
/// - [hasConfidenceRating] == true && [confidence] ≥ [threshold] → passWithRating.
/// - [hasConfidenceRating] == false → passNoRating (bất kể [confidence]).
ConfidenceGateResult evaluateConfidenceGate({
  required bool hasConfidenceRating,
  required double confidence,
  double threshold = PronunciationConstants.confidenceThreshold,
}) {
  if (!hasConfidenceRating) return ConfidenceGateResult.passNoRating;
  if (confidence < threshold) return ConfidenceGateResult.rejectLowConfidence;
  return ConfidenceGateResult.passWithRating;
}

/// Kết quả cổng ngôn ngữ (step4_ml_kit — ML Kit Language Identification).
enum LanguageGateResult {
  /// Ngôn ngữ xác định là tiếng Anh → cho qua.
  pass,

  /// Không xác định được ngôn ngữ ('und') → VẪN chấm, controller sẽ ghi log.
  passUndetermined,

  /// Ngôn ngữ xác định nhưng khác tiếng Anh → từ chối chấm.
  rejectNotEnglish,
}

/// Đánh giá cổng ngôn ngữ theo mã ngôn ngữ ML Kit trả về.
///
/// - `'en'` → pass.
/// - `'und'` → passUndetermined.
/// - Mã xác định khác (`'vi'`, `'fr'`, …) → rejectNotEnglish.
LanguageGateResult evaluateLanguageGate(String code) {
  switch (code) {
    case 'en':
      return LanguageGateResult.pass;
    case 'und':
      return LanguageGateResult.passUndetermined;
    default:
      return LanguageGateResult.rejectNotEnglish;
  }
}
