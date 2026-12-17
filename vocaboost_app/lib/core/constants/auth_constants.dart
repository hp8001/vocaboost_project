/// Hằng số cấu hình cho luồng xác thực / màn Splash (P11-3).
abstract final class SplashConstants {
  SplashConstants._();

  /// Watchdog của màn Splash: nếu trạng thái đăng nhập / đọc hồ sơ chưa
  /// hoàn tất sau khoảng thời gian này thì hiện thông báo + nút "Thử lại".
  static const Duration splashTimeout = Duration(seconds: 12);

  /// Ngưỡng "grace" chống nhấp nháy (B1): trạng thái "đã đăng nhập nhưng
  /// hồ sơ users/{uid} chưa tồn tại" phải kéo dài liên tục ≥ khoảng này
  /// mới hiện thông báo thiếu hồ sơ.
  static const Duration profileMissingGrace = Duration(seconds: 3);
}

/// Hằng số màn Quên mật khẩu.
abstract final class PasswordResetConstants {
  PasswordResetConstants._();

  /// Thời gian chờ giữa hai lần gửi email đặt lại mật khẩu.
  static const Duration resendCooldown = Duration(seconds: 60);
}
