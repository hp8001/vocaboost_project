/// Cấu hình Luyện phát âm (P9).
///
/// Nguồn sự thật: docs/master_plan_v33.json > pronunciation_flow,
/// stt_normalization, tech_stack.ai_ml.confidence_gate.
/// Không rải số trong code (quy tắc dự án).
abstract final class PronunciationConstants {
  PronunciationConstants._();

  // ── Confidence gate (cổng độ tin cậy STT) ──
  /// Ngưỡng confidence của kết quả STT (0.0–1.0).
  ///
  /// Là NGƯỠNG KHỞI ĐIỂM — sẽ được tinh chỉnh bằng thực nghiệm ở tuần 12, 15
  /// (plan v33 > tech_stack.ai_ml.confidence_gate.confidence_threshold_note).
  static const double confidenceThreshold = 0.7;

  // ── Ngưỡng điểm & phân loại (pronunciation_flow.step9) ──
  /// Điểm tối thiểu để coi là đạt (được cộng XP).
  static const int minPassScore = 70;

  /// Phân loại Xuất sắc: 90–100.
  static const int excellentMinScore = 90;

  /// Phân loại Tốt: 70–89.
  static const int goodMinScore = 70;

  /// Phân loại Khá: 50–69.
  static const int fairMinScore = 50;

  // ── XP theo tier (pronunciation_flow.step11 / xp_gamification) ──
  /// XP cho tier Xuất sắc.
  static const int excellentXp = 15;

  /// XP cho tier Tốt.
  static const int goodXp = 8;
}
