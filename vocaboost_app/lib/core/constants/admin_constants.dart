/// Cấu hình phân hệ Quản trị (P12-1).
///
/// Mọi số giới hạn / thời gian của màn admin phải nằm ở đây
/// (quy tắc dự án: không rải số magic trong code).
abstract final class AdminConstants {
  AdminConstants._();

  /// Giới hạn số tài khoản đọc một lần (danh sách Người dùng).
  static const int userListLimit = 200;

  /// Thời gian chờ tối đa cho thao tác khóa/mở khóa tài khoản.
  static const Duration writeTimeout = Duration(seconds: 8);
}
