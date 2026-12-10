import '../../../core/utils/date_utils.dart';
import 'study_forecast.dart';

/// Dựng chuỗi hiển thị của một [StudyForecast] — dùng chung cho màn Thống kê
/// (P10-2) và thẻ "Dự báo tiến độ" trên Home (P10-3b).
///
/// Giữ NGUYÊN VĂN các chuỗi của `_ForecastCard` trong statistics_screen.dart để
/// test màn Thống kê hiện có pass nguyên văn.
String studyForecastMessage(StudyForecast forecast) {
  return switch (forecast) {
    NotEnoughData() => 'Chưa đủ dữ liệu để dự báo',
    Completed() => 'Bạn đã học hết toàn bộ từ vựng',
    Estimate(
      :final remainingWords,
      :final estimatedDate,
      :final daysRemaining,
      :final isFarFuture,
    ) =>
      isFarFuture
          ? 'Dự kiến học hết $remainingWords từ còn lại vào '
              '${formatVietnamDate(estimatedDate)} (hơn 1 năm nữa)'
          : 'Dự kiến học hết $remainingWords từ còn lại vào '
              '${formatVietnamDate(estimatedDate)} '
              '(khoảng $daysRemaining ngày nữa)',
  };
}
