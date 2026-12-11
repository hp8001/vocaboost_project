import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/profile_constants.dart';
import 'package:vocaboost_app/features/profile/domain/profile_validation.dart';

void main() {
  group('ProfileValidation.displayName', () {
    test('hợp lệ: giữ nguyên giá trị đã chuẩn hóa', () {
      final result = ProfileValidation.displayName('Minh');
      expect(result.isValid, isTrue);
      expect(result.normalized, 'Minh');
      expect(result.errorMessage, isNull);
    });

    test('trim hai đầu', () {
      final result = ProfileValidation.displayName('  Minh  ');
      expect(result.isValid, isTrue);
      expect(result.normalized, 'Minh');
    });

    test('gộp khoảng trắng liên tiếp thành một', () {
      final result = ProfileValidation.displayName('Minh   Nguyen');
      expect(result.isValid, isTrue);
      expect(result.normalized, 'Minh Nguyen');
    });

    test('rỗng -> lỗi', () {
      final result = ProfileValidation.displayName('');
      expect(result.isValid, isFalse);
      expect(result.errorMessage, 'Vui lòng nhập tên hiển thị');
    });

    test('chỉ khoảng trắng -> lỗi', () {
      final result = ProfileValidation.displayName('   ');
      expect(result.isValid, isFalse);
      expect(result.errorMessage, 'Vui lòng nhập tên hiển thị');
    });

    test('min-1 bị từ chối', () {
      final result = ProfileValidation.displayName('A');
      expect(result.isValid, isFalse);
      expect(
        result.errorMessage,
        'Tên hiển thị phải có ít nhất '
        '${ProfileConstants.displayNameMinLength} ký tự',
      );
    });

    test('min hợp lệ', () {
      final result = ProfileValidation.displayName('An');
      expect(result.isValid, isTrue);
    });

    test('max hợp lệ', () {
      final result = ProfileValidation.displayName('a' * ProfileConstants.displayNameMaxLength);
      expect(result.isValid, isTrue);
      expect(result.normalized.runes.length, ProfileConstants.displayNameMaxLength);
    });

    test('max+1 bị từ chối', () {
      final result = ProfileValidation.displayName('a' * (ProfileConstants.displayNameMaxLength + 1));
      expect(result.isValid, isFalse);
      expect(
        result.errorMessage,
        'Tên hiển thị không được vượt quá '
        '${ProfileConstants.displayNameMaxLength} ký tự',
      );
    });

    test('tiếng Việt có dấu: Đức hợp lệ (3 rune)', () {
      final result = ProfileValidation.displayName('Đức');
      expect(result.isValid, isTrue);
      expect(result.normalized, 'Đức');
    });

    test('tiếng Việt có dấu ở biên min (2 rune): Bé hợp lệ', () {
      final result = ProfileValidation.displayName('Bé');
      expect(result.isValid, isTrue);
      expect(result.normalized.runes.length, 2);
    });

    test('tên có emoji ở biên min (2 rune) hợp lệ', () {
      final result = ProfileValidation.displayName('😀a');
      expect(result.isValid, isTrue);
      expect(result.normalized.runes.length, 2);
    });

    test('tên có emoji ở biên max (30 rune) hợp lệ', () {
      final name = '😀${'a' * (ProfileConstants.displayNameMaxLength - 1)}';
      final result = ProfileValidation.displayName(name);
      expect(result.isValid, isTrue);
      expect(result.normalized.runes.length, ProfileConstants.displayNameMaxLength);
    });

    test('tên có emoji vượt max (31 rune) bị từ chối', () {
      final name = '😀${'a' * ProfileConstants.displayNameMaxLength}';
      final result = ProfileValidation.displayName(name);
      expect(result.isValid, isFalse);
      expect(
        result.errorMessage,
        'Tên hiển thị không được vượt quá '
        '${ProfileConstants.displayNameMaxLength} ký tự',
      );
    });
  });
}
