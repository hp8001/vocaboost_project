import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/profile/domain/avatar_initials.dart';
import 'package:vocaboost_app/features/profile/presentation/widgets/user_avatar.dart';

Widget _wrap(Widget child) =>
    MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  group('UserAvatar — InitialsAvatar (chữ cái đầu + màu theo uid)', () {
    testWidgets('hiện chữ cái đầu IN HOA', (tester) async {
      await tester.pumpWidget(
        _wrap(const UserAvatar(displayName: 'đức', uid: 'u1')),
      );
      expect(find.text('Đ'), findsOneWidget);
    });

    testWidgets('tên rỗng/toàn khoảng trắng → ký tự thay thế', (tester) async {
      await tester.pumpWidget(
        _wrap(const UserAvatar(displayName: '   ', uid: 'u1')),
      );
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('màu vòng tròn khớp bảng màu theo chỉ số uid', (tester) async {
      await tester.pumpWidget(
        _wrap(const UserAvatar(displayName: 'Minh', uid: 'u1')),
      );
      final circle = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      final context = tester.element(find.byType(CircleAvatar));
      final scheme = Theme.of(context).colorScheme;
      final expected = AvatarPalette.colorFor(
        scheme,
        AvatarColorIndex.of('u1'),
      );
      expect(circle.backgroundColor, expected.background);
    });
  });

  group('UserAvatar — NetworkAvatar (ảnh Google https)', () {
    testWidgets(
        'photoUrl https → có Image mạng; lỗi tải (test binding) → fallback chữ cái đầu',
        (tester) async {
      await tester.pumpWidget(
        _wrap(
          const UserAvatar(
            displayName: 'Minh',
            uid: 'u1',
            photoUrl: 'https://lh3.googleusercontent.com/a.png',
          ),
        ),
      );
      await tester.pump();
      // Có widget ảnh mạng trong cây (đã cố tải).
      expect(find.byType(Image), findsOneWidget);
      // Test binding trả lỗi ảnh → dự phòng chữ cái đầu.
      expect(find.text('M'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('photoUrl http → InitialsAvatar, không tải ảnh', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const UserAvatar(
            displayName: 'Minh',
            uid: 'u1',
            photoUrl: 'http://example.com/a.png',
          ),
        ),
      );
      expect(find.byType(Image), findsNothing);
      expect(find.text('M'), findsOneWidget);
    });

    testWidgets('photoUrl null → InitialsAvatar', (tester) async {
      await tester.pumpWidget(
        _wrap(const UserAvatar(displayName: 'Minh', uid: 'u1')),
      );
      expect(find.byType(Image), findsNothing);
      expect(find.text('M'), findsOneWidget);
    });
  });
}
