// Quyết định điều hướng theo trạng thái xác thực (P4).
//
// Logic thuần Dart, không import Flutter/Firebase — dùng cho router
// và có unit test riêng.

/// Các đích điều hướng chính của app.
enum AuthDestination { splash, onboarding, login, home, admin }

/// Trạng thái hồ sơ người dùng hiện tại (sau khi đã loại hồ sơ lệch uid).
///
/// - [loading]: provider đang tải và CHƯA có hồ sơ hợp lệ.
/// - [error]: đọc hồ sơ lỗi (timeout/mất mạng) và CHƯA có hồ sơ hợp lệ.
/// - [missing]: hồ sơ chưa tồn tại (doc chưa được tạo) hoặc thuộc uid khác.
/// - [ready]: có hồ sơ hợp lệ (cùng uid) — cho phép điều hướng theo role.
enum ProfileStatus { loading, error, missing, ready }

/// Kết quả quyết định điều hướng từ [decideAuthRedirect].
class AuthRedirectDecision {
  const AuthRedirectDecision({required this.destination});

  final AuthDestination destination;
}

/// Quyết định đích đến dựa trên trạng thái xác thực hiện tại.
///
/// - Đang kiểm tra (auth loading) → splash.
/// - Chưa đăng nhập: chưa xem onboarding → onboarding; đã xem → login.
/// - Đã đăng nhập nhưng chưa có hồ sơ hợp lệ (loading/error/missing) → splash
///   (Splash hiển thị lỗi/nút "Thử lại"; tuyệt đối không rơi về home mặc định).
/// - Đã đăng nhập + hồ sơ hợp lệ: isDisabled → login; admin → admin; còn lại → home.
AuthRedirectDecision decideAuthRedirect({
  required bool isLoading,
  required bool isSignedIn,
  required bool onboardingSeen,
  required ProfileStatus profileStatus,
  String? role,
  bool? isDisabled,
}) {
  if (isLoading) {
    return const AuthRedirectDecision(destination: AuthDestination.splash);
  }
  if (!isSignedIn) {
    return AuthRedirectDecision(
      destination: onboardingSeen ? AuthDestination.login : AuthDestination.onboarding,
    );
  }
  switch (profileStatus) {
    case ProfileStatus.loading:
    case ProfileStatus.error:
    case ProfileStatus.missing:
      return const AuthRedirectDecision(destination: AuthDestination.splash);
    case ProfileStatus.ready:
      break;
  }
  if (isDisabled == true) {
    return const AuthRedirectDecision(destination: AuthDestination.login);
  }
  return AuthRedirectDecision(
    destination: role == 'admin' ? AuthDestination.admin : AuthDestination.home,
  );
}

/// Route admin chỉ truy cập được khi role == 'admin'
/// (kiểm tra ở router, không chỉ ẩn nút).
bool canAccessAdmin(String? role) => role == 'admin';
