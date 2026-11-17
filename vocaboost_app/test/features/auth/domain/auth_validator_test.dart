import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/auth/domain/auth_validator.dart';

void main() {
  group('validateEmail', () {
    test('email hợp lệ', () {
      expect(validateEmail('minh@example.com'), isNull);
    });

    test('rỗng', () {
      expect(validateEmail(''), 'Vui lòng nhập email');
      expect(validateEmail('   '), 'Vui lòng nhập email');
    });

    test('không đúng định dạng', () {
      expect(validateEmail('abc'), 'Email không hợp lệ');
      expect(validateEmail('a@b'), 'Email không hợp lệ');
      expect(validateEmail('a b@c.com'), 'Email không hợp lệ');
    });
  });

  group('validatePassword', () {
    test('hợp lệ', () {
      expect(validatePassword('123456'), isNull);
    });

    test('rỗng', () {
      expect(validatePassword(''), 'Vui lòng nhập mật khẩu');
    });

    test('ngắn hơn 6 ký tự', () {
      expect(validatePassword('12345'), 'Mật khẩu phải có ít nhất 6 ký tự');
    });
  });

  group('validateConfirmPassword', () {
    test('khớp', () {
      expect(validateConfirmPassword('123456', '123456'), isNull);
    });

    test('rỗng', () {
      expect(validateConfirmPassword('123456', ''), 'Vui lòng nhập lại mật khẩu');
    });

    test('không khớp', () {
      expect(validateConfirmPassword('123456', '654321'), 'Mật khẩu xác nhận không khớp');
    });
  });

  group('validateDisplayName', () {
    test('hợp lệ', () {
      expect(validateDisplayName('Minh'), isNull);
    });

    test('rỗng', () {
      expect(validateDisplayName(''), 'Vui lòng nhập tên hiển thị');
      expect(validateDisplayName('   '), 'Vui lòng nhập tên hiển thị');
    });
  });
}
