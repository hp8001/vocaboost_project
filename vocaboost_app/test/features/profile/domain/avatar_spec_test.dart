import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/profile/domain/avatar_initials.dart';
import 'package:vocaboost_app/features/profile/domain/avatar_spec.dart';

void main() {
  group('AvatarSpec.of', () {
    test('photoUrl https hợp lệ (có host) → NetworkAvatar', () {
      final spec = AvatarSpec.of(
        displayName: 'Minh',
        uid: 'u1',
        photoUrl: 'https://example.com/a.png',
      );
      expect(spec, isA<NetworkAvatar>());
      expect((spec as NetworkAvatar).url, 'https://example.com/a.png');
    });

    test('trim photoUrl trước khi parse → vẫn NetworkAvatar', () {
      final spec = AvatarSpec.of(
        displayName: 'Minh',
        uid: 'u1',
        photoUrl: '  https://example.com/a.png  ',
      );
      expect(spec, isA<NetworkAvatar>());
    });

    test('photoUrl null → InitialsAvatar (chữ + màu theo uid)', () {
      final spec = AvatarSpec.of(displayName: 'Minh', uid: 'u1');
      expect(spec, isA<InitialsAvatar>());
      final initials = spec as InitialsAvatar;
      expect(initials.letter, 'M');
      expect(initials.colorIndex, AvatarColorIndex.of('u1'));
    });

    test('photoUrl rỗng → InitialsAvatar', () {
      final spec = AvatarSpec.of(displayName: 'An', uid: 'u2', photoUrl: '');
      expect(spec, isA<InitialsAvatar>());
    });

    test('photoUrl chỉ khoảng trắng → InitialsAvatar', () {
      final spec = AvatarSpec.of(displayName: 'An', uid: 'u2', photoUrl: '   ');
      expect(spec, isA<InitialsAvatar>());
    });

    test('photoUrl scheme http → InitialsAvatar', () {
      final spec = AvatarSpec.of(
        displayName: 'An',
        uid: 'u2',
        photoUrl: 'http://example.com/a.png',
      );
      expect(spec, isA<InitialsAvatar>());
    });

    test('photoUrl không phải URL → InitialsAvatar', () {
      final spec = AvatarSpec.of(
        displayName: 'An',
        uid: 'u2',
        photoUrl: 'không phải URL',
      );
      expect(spec, isA<InitialsAvatar>());
    });

    test('photoUrl scheme data: → InitialsAvatar', () {
      final spec = AvatarSpec.of(
        displayName: 'An',
        uid: 'u2',
        photoUrl: 'data:image/png;base64,iVBORw0KGgo=',
      );
      expect(spec, isA<InitialsAvatar>());
    });

    test('photoUrl scheme file: → InitialsAvatar', () {
      final spec = AvatarSpec.of(
        displayName: 'An',
        uid: 'u2',
        photoUrl: 'file:///tmp/a.png',
      );
      expect(spec, isA<InitialsAvatar>());
    });

    test('photoUrl https nhưng không có host → InitialsAvatar', () {
      final spec = AvatarSpec.of(
        displayName: 'An',
        uid: 'u2',
        photoUrl: 'https://',
      );
      expect(spec, isA<InitialsAvatar>());
    });
  });
}
