/// Hằng số cấu hình UI dùng chung (P7a-3b).
abstract final class UiConstants {
  UiConstants._();

  /// Giới hạn tỉ lệ cỡ chữ hệ thống tối đa (tránh overflow bố cục khi
  /// người dùng đặt cỡ chữ máy rất lớn). Chọn 1.3 là đánh đổi về khả năng
  /// tiếp cận (accessibility) để đổi lấy UI không tràn.
  static const double maxTextScaleFactor = 1.3;

  /// Khoảng cách giữa các ô trong lưới Luyện tập (Home).
  static const double practiceGridSpacing = 12;

  /// Chiều cao tối thiểu của một ô trong lưới Luyện tập (Home).
  static const double practiceTileMinHeight = 56;

  /// Kích thước icon trong ô lưới Luyện tập (Home).
  static const double practiceTileIconSize = 24;

  /// Padding trong của mỗi ô lưới Luyện tập (Home).
  static const double practiceTilePadding = 12;

  /// Khoảng cách giữa icon và nhãn trong ô lưới Luyện tập (Home).
  static const double practiceTileContentGap = 12;

  /// Bán kính bo góc của ô lưới Luyện tập (Home).
  static const double practiceTileBorderRadius = 12;

  /// Slogan chính thức của ứng dụng (hiển thị ở Splash & Login).
  static const String appSlogan = 'Hỗ trợ học từ vựng tiếng Anh';
}
