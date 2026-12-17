import 'package:firebase_auth/firebase_auth.dart';

/// Kết quả của việc gửi email đặt lại mật khẩu.
enum PasswordResetOutcome { sent, invalidEmail, tooManyRequests, network, failed }

/// Ánh xạ mã lỗi của FirebaseAuthException sang kết quả (hàm thuần, test được).
///
/// `user-not-found` được coi như đã gửi: ứng dụng không tiết lộ email có
/// đăng ký hay chưa.
PasswordResetOutcome mapPasswordResetErrorCode(String code) {
  switch (code) {
    case 'user-not-found':
      return PasswordResetOutcome.sent;
    case 'invalid-email':
      return PasswordResetOutcome.invalidEmail;
    case 'too-many-requests':
      return PasswordResetOutcome.tooManyRequests;
    case 'network-request-failed':
      return PasswordResetOutcome.network;
    default:
      return PasswordResetOutcome.failed;
  }
}

/// Gửi email đặt lại mật khẩu (email mặc định của Firebase Authentication).
abstract class PasswordResetService {
  Future<PasswordResetOutcome> sendResetEmail(String email);
}

class FirebasePasswordResetService implements PasswordResetService {
  FirebasePasswordResetService(this._auth);

  final FirebaseAuth _auth;

  @override
  Future<PasswordResetOutcome> sendResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return PasswordResetOutcome.sent;
    } on FirebaseAuthException catch (e) {
      return mapPasswordResetErrorCode(e.code);
    } catch (_) {
      return PasswordResetOutcome.failed;
    }
  }
}
