import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Thông tin lỗi đã được dịch sang tiếng Việt để hiển thị trên màn hình.
class AuthErrorInfo {
  const AuthErrorInfo({this.field, required this.message, this.isSilent = false});

  /// `'email'`, `'password'` hoặc null (lỗi tổng quát, hiển thị ngoài field).
  final String? field;

  /// Thông báo tiếng Việt.
  final String message;

  /// `true` với các trường hợp không cần hiển thị (ví dụ người dùng
  /// hủy đăng nhập Google).
  final bool isSilent;
}

/// Phân loại lỗi thành [AuthErrorInfo] tương ứng.
///
/// [isLogin] khác biệt câu thông báo khi sai email/mật khẩu ở màn
/// đăng nhập (gộp chung) so với đăng ký.
AuthErrorInfo classifyAuthError(Object error, {required bool isLogin}) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'email-already-in-use' =>
        const AuthErrorInfo(field: 'email', message: 'Email này đã được đăng ký.'),
      'invalid-email' =>
        const AuthErrorInfo(field: 'email', message: 'Email không hợp lệ.'),
      'weak-password' =>
        const AuthErrorInfo(field: 'password', message: 'Mật khẩu quá yếu (ít nhất 6 ký tự).'),
      'wrong-password' || 'user-not-found' => isLogin
          ? const AuthErrorInfo(
              field: 'password', message: 'Email hoặc mật khẩu không đúng.')
          : const AuthErrorInfo(message: 'Email hoặc mật khẩu không đúng.'),
      'user-disabled' =>
        const AuthErrorInfo(message: 'Tài khoản đã bị vô hiệu hóa.'),
      'too-many-requests' =>
        const AuthErrorInfo(message: 'Quá nhiều lần thử. Vui lòng thử lại sau.'),
      'network-request-failed' => const AuthErrorInfo(
          message: 'Lỗi mạng, vui lòng kiểm tra kết nối.'),
      'operation-not-allowed' =>
        const AuthErrorInfo(message: 'Tính năng này chưa được bật.'),
      _ => const AuthErrorInfo(message: 'Đã xảy ra lỗi. Vui lòng thử lại.'),
    };
  }
  if (error is GoogleSignInException) {
    return switch (error.code) {
      GoogleSignInExceptionCode.canceled =>
        const AuthErrorInfo(message: '', isSilent: true),
      GoogleSignInExceptionCode.clientConfigurationError => const AuthErrorInfo(
          message: 'Đăng nhập Google chưa được cấu hình đúng trên thiết bị.'),
      _ => const AuthErrorInfo(
          message: 'Đăng nhập Google thất bại. Vui lòng thử lại.'),
    };
  }
  return const AuthErrorInfo(message: 'Đã xảy ra lỗi. Vui lòng thử lại.');
}
