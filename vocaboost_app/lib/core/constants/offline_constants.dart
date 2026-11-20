/// Hằng số cấu hình cho tính năng dữ liệu offline (P5-offline).
///
/// Không rải số trong code (quy tắc dự án) — mọi ngưỡng/key đặt ở đây.
abstract final class OfflineConstants {
  OfflineConstants._();

  /// Khoảng tối thiểu giữa hai lần prefetch THÀNH CÔNG (24 giờ).
  static const Duration prefetchMinInterval = Duration(hours: 24);

  /// Key SharedPreferences lưu mốc UTC của lần prefetch thành công gần nhất.
  static const String prefetchLastRunKey = 'prefetch_active_data_last_run_utc';

  /// Khoảng nghỉ sau một lần prefetch THẤT BẠI trong cùng phiên chạy app.
  static const Duration prefetchRetryCooldown = Duration(minutes: 10);

  /// Timeout cho mỗi lần `get(GetOptions(source: Source.server))` khi prefetch.
  static const Duration prefetchServerTimeout = Duration(seconds: 30);
}
