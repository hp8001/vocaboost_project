/// Hằng số cấu hình tính năng học (P7a).
abstract final class LearningConstants {
  LearningConstants._();

  /// Số từ mới tối đa trong một phiên học chủ đề.
  static const int newWordsPerSession = 10;

  /// Số từ đến hạn tối đa trong một phiên ôn tập (L05).
  static const int reviewSessionLimit = 20;

  /// Ngưỡng stability (ngày) để coi một từ là Thuần thục trên màn danh
  /// sách từ (L13): state `review` VÀ stability ≥ ngưỡng này VÀ totalReviews ≥
  /// [masteredMinReviews]. Một hằng số duy nhất — user có thể đổi.
  static const double masteredStabilityDays = 7.0;

  /// Số lượt ôn tối thiểu khi xét Thuần thục (bổ sung cho stability).
  static const int masteredMinReviews = 2;
}
