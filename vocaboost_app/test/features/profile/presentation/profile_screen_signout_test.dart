import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_auth_repository.dart';
import 'profile_screen_test.dart'; // pumpProfile

class _GateSignOutAuth extends FakeAuthRepository {
  final gate = Completer<void>();
  Object? errorToThrow;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    await gate.future;
  }
}

void main() {
  group('ProfileScreen — đăng xuất', () {
    testWidgets('xác nhận → vòng quay tải trong lúc signOut chờ (không nháy "Chưa có hồ sơ.")',
        (tester) async {
      final auth = _GateSignOutAuth();
      await pumpProfile(tester, authRepo: auth);
      await tester.pumpAndSettle();

      expect(find.text('Minh'), findsNWidgets(2));

      await tester.ensureVisible(find.byKey(const Key('signOutTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signOutTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Đăng xuất'),
      ));
      // Không dùng pumpAndSettle ở đây: vòng quay tải không bao giờ 'settle'.
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Chưa có hồ sơ.'), findsNothing);
      expect(find.text('Minh'), findsNothing);

      // SignOut xong nhưng authState bị đóng băng trong test → `_signingOut`
      // vẫn true (router sẽ chuyển trang trong thực tế). Chỉ cần không crash.
      auth.gate.complete();
      await tester.pump();
      await tester.pump();
    });

    testWidgets('signOut lỗi → bỏ cờ + SnackBar', (tester) async {
      final auth = _GateSignOutAuth()..errorToThrow = Exception('boom');
      await pumpProfile(tester, authRepo: auth);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('signOutTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signOutTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Đăng xuất'),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Không thể đăng xuất. Vui lòng thử lại.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Minh'), findsNWidgets(2));

      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });
}
