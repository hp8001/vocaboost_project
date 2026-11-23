/// Hằng số cấu hình UI dùng chung (P7a-3b).
abstract final class UiConstants {
  UiConstants._();

  /// Giới hạn tỉ lệ cỡ chữ hệ thống tối đa (tránh overflow bố cục khi
  /// người dùng đặt cỡ chữ máy rất lớn). Chọn 1.3 là đánh đổi về khả năng
  /// tiếp cận (accessibility) để đổi lấy UI không tràn.
  static const double maxTextScaleFactor = 1.3;
}
