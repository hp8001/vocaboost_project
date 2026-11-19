/// Cấu hình FSRS — nguồn sự thật duy nhất cho mọi hằng số liên quan FSRS.
/// Không rải số trong code (quy tắc dự án).
abstract final class FsrsConstants {
  FsrsConstants._();

  /// Tỉ lệ ghi nhớ mong muốn (desired retention) khi lập lịch.
  static const double desiredRetention = 0.9;

  /// Các bước học ngắn hạn cho từ ở trạng thái Learning.
  /// Quyết định P6A (a)-A4: để RỖNG → lịch theo ngày, thẻ không cần step.
  static const List<Duration> learningSteps = <Duration>[];

  /// Các bước ôn lại cho từ ở trạng thái Relearning.
  /// Quyết định (a)-A4: để RỖNG → Again ở Review không vào Relearning.
  static const List<Duration> relearningSteps = <Duration>[];

  /// Bật/tắt fuzzing (làm nhiễu nhẹ khoảng ôn).
  /// Quyết định P6A (b): FALSE ở production; test luôn dùng false.
  static const bool enableFuzzing = false;

  /// Chặn trên của khoảng ôn (ngày).
  static const int maximumInterval = 36500;

  /// Ngưỡng difficulty của quy tắc từ yếu (isWeak).
  static const double weakDifficultyThreshold = 7.0;

  /// Số lượt ôn tối thiểu để xét isWeak.
  static const int weakMinReviews = 3;

  /// Rating tối thiểu tính là đúng (tăng correctReviews): Hard = 2.
  static const int correctMinRating = 2;
}
