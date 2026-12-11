import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/profile_constants.dart';
import 'package:vocaboost_app/features/profile/domain/avatar_initials.dart';

void main() {
  group('AvatarInitials.of', () {
    test('chữ thường → hoa', () {
      expect(AvatarInitials.of('minh'), 'M');
    });

    test('tiếng Việt có dấu: Đức → Đ', () {
      expect(AvatarInitials.of('Đức'), 'Đ');
    });

    test('emoji đầu tên giữ nguyên (rune đầu tiên)', () {
      expect(AvatarInitials.of('🙂hello'), '🙂');
    });

    test('nhiều khoảng trắng đầu → bỏ qua', () {
      expect(AvatarInitials.of('   Minh'), 'M');
    });

    test('rỗng → ký tự thay thế', () {
      expect(AvatarInitials.of(''), ProfileConstants.avatarFallbackCharacter);
    });

    test('toàn khoảng trắng → ký tự thay thế', () {
      expect(AvatarInitials.of('   '), ProfileConstants.avatarFallbackCharacter);
    });
  });

  group('AvatarColorIndex.of', () {
    test('giá trị tham chiếu khóa thuật toán (FNV-1a 32-bit)', () {
      expect(AvatarColorIndex.of('user1'), 3);
      expect(AvatarColorIndex.of('abc123XYZ'), 0);
      expect(AvatarColorIndex.of('4kT9xQ2mNvB7LpZs8RdYcWeUaH13'), 3);
      expect(AvatarColorIndex.of('u'), 2);
    });

    test('uid rỗng → 0', () {
      expect(AvatarColorIndex.of(''), 0);
    });

    test('cùng uid → cùng kết quả (ổn định)', () {
      expect(AvatarColorIndex.of('user1'), AvatarColorIndex.of('user1'));
      expect(AvatarColorIndex.of('abc123XYZ'), AvatarColorIndex.of('abc123XYZ'));
    });

    test('luôn nằm trong avatarPaletteSize', () {
      for (final uid in ['user1', 'abc123XYZ', '4kT9xQ2mNvB7LpZs8RdYcWeUaH13', 'u', 'other']) {
        final index = AvatarColorIndex.of(uid);
        expect(index, greaterThanOrEqualTo(0));
        expect(index, lessThan(ProfileConstants.avatarPaletteSize));
      }
    });
  });
}
