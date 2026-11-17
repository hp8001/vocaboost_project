// Quyết định điều hướng theo trạng thái xác thực (P4).
//
// Logic thuần Dart, không import Flutter/Firebase — dùng cho router
// và có unit test riêng.

/// Các đích điều hướng chính của app.
enum AuthDestination { splash, onboarding, login, home, admin }

/// Kết quả quyết định điều hướng từ [decideAuthRedirect].
class AuthRedirectDecision {
  const AuthRedirectDecision({required this.destination, required this.forceSignOut});

  final AuthDestination destination;

  /// `true` khi tài khoản bị khóa (isDisabled == true) → cần signOut
  /// trước khi về /login.
  final bool forceSignOut;
}

/// Quyết định đích đến dựa trên trạng thái xác thực hiện tại.
///
/// - Đang kiểm tra (loading) → splash.
/// - Chưa đăng nhập: chưa xem onboarding → onboarding; đã xem → login.
/// - Đã đăng nhập: isDisabled → login (kèm cờ signOut); admin → admin;
///   còn lại → home.
AuthRedirectDecision decideAuthRedirect({
  required bool isLoading,
  required bool isSignedIn,
  required bool onboardingSeen,
  String? role,
  bool? isDisabled,
}) {
  if (isLoading) {
    return const AuthRedirectDecision(destination: AuthDestination.splash, forceSignOut: false);
  }
  if (!isSignedIn) {
    return AuthRedirectDecision(
      destination: onboardingSeen ? AuthDestination.login : AuthDestination.onboarding,
      forceSignOut: false,
    );
  }
  if (isDisabled == true) {
    return const AuthRedirectDecision(destination: AuthDestination.login, forceSignOut: true);
  }
  return AuthRedirectDecision(
    destination: role == 'admin' ? AuthDestination.admin : AuthDestination.home,
    forceSignOut: false,
  );
}

/// Route admin chỉ truy cập được khi role == 'admin'
/// (kiểm tra ở router, không chỉ ẩn nút).
bool canAccessAdmin(String? role) => role == 'admin';
