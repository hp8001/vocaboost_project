/// Hằng số cấu hình Thống kê & Dự báo (P10-1).
///
/// Nguồn sự thật: docs/master_plan_v33.json > screens[statistics],
/// project_plan tuần 13 (study forecast, topic suggestion).
/// Không rải số trong code (quy tắc dự án).
abstract final class StatisticsConstants {
  StatisticsConstants._();

  /// Cửa sổ mặc định của biểu đồ từ học theo ngày (7 ngày).
  static const int wordsPerDayWindow7Days = 7;

  /// Cửa sổ 30 ngày cho biểu đồ từ học.
  static const int wordsPerDayWindow30Days = 30;

  /// Ngưỡng số ngày còn lại để coi dự báo là XA (isFarFuture = true).
  static const int studyForecastFarFutureDays = 365;

  /// Số chữ số thập phân khi làm tròn điểm phát âm trung bình.
  static const int averagePronunciationRoundDigits = 1;

  /// Cơ số thập phân dùng khi làm tròn (10^roundDigits).
  static const int roundingBaseTen = 10;

  /// Tổng lượt ôn tối thiểu để một chủ đề được tính độ chính xác (accuracy).
  static const int minTotalReviewsForAccuracy = 1;

  /// Điểm phát âm phải LỚN HƠN giá trị này mới được tính trung bình
  /// (từ chưa luyện có điểm 0 → không tính).
  static const int pronunciationScoreFloor = 0;

  /// Số phiên tối đa đọc một lần cho Thống kê (limit cắt phần CŨ).
  static const int studySessionsFetchLimit = 500;

  /// Bước nhãn trục ngày của LineChart khi xem 7 ngày (mỗi ngày 1 nhãn).
  static const int lineChartDayLabelInterval7Days = 1;

  /// Bước nhãn trục ngày của LineChart khi xem 30 ngày (mỗi 5 ngày 1 nhãn).
  static const int lineChartDayLabelInterval30Days = 5;

  /// Số chữ số thập phân khi hiển thị mức độ yếu (difficulty) trên màn L17
  /// (vd `8,2`). Không rải số trong code (quy tắc dự án).
  static const int weakWordDifficultyDigits = 1;
}
