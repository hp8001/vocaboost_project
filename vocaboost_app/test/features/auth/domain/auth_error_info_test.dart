import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:vocaboost_app/features/auth/presentation/auth_error_info.dart';

/// FirebaseAuthException có constructor @protected — dùng subclass để
/// khởi tạo trong test.
class _FirebaseAuthExceptionFixtures extends FirebaseAuthException {
  _FirebaseAuthExceptionFixtures(String code) : super(code: code);
}

void main() {
  group('classifyAuthError — Firebase', () {
    test('email-already-in-use -> field email', () {
      final info = classifyAuthError(
        _FirebaseAuthExceptionFixtures('email-already-in-use'),
        isLogin: false,
      );
      expect(info.field, 'email');
      expect(info.message, 'Email này đã được đăng ký.');
    });

    test('invalid-email -> field email', () {
      final info = classifyAuthError(
        _FirebaseAuthExceptionFixtures('invalid-email'),
        isLogin: true,
      );
      expect(info.field, 'email');
      expect(info.message, 'Email không hợp lệ.');
    });

    test('weak-password -> field password', () {
      final info = classifyAuthError(
        _FirebaseAuthExceptionFixtures('weak-password'),
        isLogin: false,
      );
      expect(info.field, 'password');
      expect(info.message, 'Mật khẩu quá yếu (ít nhất 6 ký tự).');
    });

    test('wrong-password khi login -> gộp chung', () {
      final info = classifyAuthError(
        _FirebaseAuthExceptionFixtures('wrong-password'),
        isLogin: true,
      );
      expect(info.field, 'password');
      expect(info.message, 'Email hoặc mật khẩu không đúng.');
    });

    test('user-not-found khi đăng ký -> thông báo chung', () {
      final info = classifyAuthError(
        _FirebaseAuthExceptionFixtures('user-not-found'),
        isLogin: false,
      );
      expect(info.field, isNull);
      expect(info.message, 'Email hoặc mật khẩu không đúng.');
    });

    test('user-disabled -> thông báo khóa', () {
      final info = classifyAuthError(
        _FirebaseAuthExceptionFixtures('user-disabled'),
        isLogin: true,
      );
      expect(info.message, 'Tài khoản đã bị vô hiệu hóa.');
    });

    test('network-request-failed -> lỗi mạng', () {
      final info = classifyAuthError(
        _FirebaseAuthExceptionFixtures('network-request-failed'),
        isLogin: true,
      );
      expect(info.message, 'Lỗi mạng, vui lòng kiểm tra kết nối.');
    });

    test('code lạ -> thông báo chung', () {
      final info = classifyAuthError(
        _FirebaseAuthExceptionFixtures('some-unknown-code'),
        isLogin: true,
      );
      expect(info.message, 'Đã xảy ra lỗi. Vui lòng thử lại.');
    });
  });

  group('classifyAuthError — Google', () {
    test('người dùng hủy -> isSilent, không hiển thị', () {
      final info = classifyAuthError(
        const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
        isLogin: true,
      );
      expect(info.isSilent, isTrue);
      expect(info.message, isEmpty);
    });

    test('clientConfigurationError -> hướng dẫn cấu hình', () {
      final info = classifyAuthError(
        const GoogleSignInException(code: GoogleSignInExceptionCode.clientConfigurationError),
        isLogin: true,
      );
      expect(info.message, contains('cấu hình'));
    });
  });

  group('classifyAuthError — khác', () {
    test('lỗi ngoài lệ -> thông báo chung', () {
      final info = classifyAuthError(StateError('oops'), isLogin: true);
      expect(info.message, 'Đã xảy ra lỗi. Vui lòng thử lại.');
    });
  });
}
