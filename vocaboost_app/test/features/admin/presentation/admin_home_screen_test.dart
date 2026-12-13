import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/admin/domain/admin_stats_repository.dart';
import 'package:vocaboost_app/features/admin/presentation/providers/admin_providers.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_home_screen.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';

import '../../../helpers/fake_admin_repositories.dart';
import '../../../helpers/fake_auth_repository.dart';

GoRouter adminHomeRouter() => GoRouter(
      initialLocation: '/admin',
      routes: [
        GoRoute(path: '/admin', builder: (_, _) => const AdminHomeScreen()),
        GoRoute(
          path: '/admin/users',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('ADMIN_USERS_MARKER'))),
        ),
        GoRoute(
          path: '/admin/topics',
          builder: (_, _) => const Scaffold(
            body: Center(child: Text('ADMIN_TOPICS_MARKER')),
          ),
        ),
        GoRoute(
          path: '/admin/vocab',
          builder: (_, _) => const Scaffold(
            body: Center(child: Text('ADMIN_VOCAB_MARKER')),
          ),
        ),
      ],
    );

Future<void> pumpAdminHome(
  WidgetTester tester, {
  FakeAdminStatsRepository? statsRepo,
  FakeAuthRepository? authRepo,
  GoRouter? router,
}) async {
  final r = router ?? adminHomeRouter();
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(authRepo ?? FakeAuthRepository()),
        adminStatsRepositoryProvider.overrideWithValue(
          statsRepo ?? FakeAdminStatsRepository(),
        ),
        adminUserRepositoryProvider.overrideWithValue(FakeAdminUserRepository()),
        nowProvider.overrideWithValue(() => defaultAdminNow),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> settleSnackBar(WidgetTester tester) async {
  await tester.pumpAndSettle(const Duration(seconds: 5));
}

class _ThrowingAuthRepository extends FakeAuthRepository {
  @override
  Future<void> signOut() async => throw Exception('signout fail');
}

void main() {
  group('AdminHomeScreen', () {
    testWidgets('loading → vòng quay tải rồi hiện dữ liệu', (tester) async {
      final gate = Completer<void>();
      final stats = FakeAdminStatsRepository()..overviewGate = gate;
      await pumpAdminHome(tester, statsRepo: stats);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Tổng người dùng'), findsOneWidget);
    });

    testWidgets('hiện 3 thẻ số đúng dữ liệu', (tester) async {
      final stats = FakeAdminStatsRepository(
        overview: const AdminOverview(
          totalUsers: 128,
          totalVocabularies: 100,
          activeToday: 23,
        ),
      );
      await pumpAdminHome(tester, statsRepo: stats);
      await tester.pumpAndSettle();

      expect(find.text('Tổng người dùng'), findsOneWidget);
      expect(find.text('128'), findsOneWidget);
      expect(find.text('Tổng từ vựng'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('Hoạt động hôm nay'), findsOneWidget);
      expect(find.text('23'), findsOneWidget);
    });

    testWidgets('số 0 là giá trị hợp lệ (không có trạng thái empty)',
        (tester) async {
      await pumpAdminHome(tester);
      await tester.pumpAndSettle();
      expect(find.text('0'), findsNWidgets(3));
      expect(find.textContaining('Chưa có'), findsNothing);
    });

    testWidgets('error → thông báo + Thử lại hoạt động', (tester) async {
      final stats = FakeAdminStatsRepository()..errorToThrow = Exception('boom');
      await pumpAdminHome(tester, statsRepo: stats);
      await tester.pumpAndSettle();

      expect(find.text('Không thể tải dữ liệu.'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);

      stats.errorToThrow = null;
      stats.overview = const AdminOverview(
        totalUsers: 5,
        totalVocabularies: 6,
        activeToday: 1,
      );
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('đăng xuất: Hủy → không gọi signOut', (tester) async {
      final repo = FakeAuthRepository();
      await pumpAdminHome(tester, authRepo: repo);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Đăng xuất'));
      await tester.pumpAndSettle();
      expect(find.text('Đăng xuất?'), findsOneWidget);

      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(repo.signOutCalls, 0);
    });

    testWidgets('đăng xuất: xác nhận → gọi signOut', (tester) async {
      final repo = FakeAuthRepository();
      await pumpAdminHome(tester, authRepo: repo);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Đăng xuất'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đăng xuất'));
      // Sau xác nhận, _signingOut = true → vòng quay tải hiện vô hạn
      // (anti-flash) nên KHÔNG dùng pumpAndSettle ở đây.
      await tester.pump();
      await tester.pump();
      expect(repo.signOutCalls, 1);
    });

    testWidgets('đăng xuất lỗi → SnackBar, không đổi trạng thái màn hình',
        (tester) async {
      await pumpAdminHome(tester, authRepo: _ThrowingAuthRepository());
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Đăng xuất'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đăng xuất'));
      await tester.pumpAndSettle();

      expect(find.text('Không thể đăng xuất. Vui lòng thử lại.'), findsOneWidget);
      expect(find.text('Tổng người dùng'), findsOneWidget);
      await settleSnackBar(tester);
    });
  });
  group('AdminHomeScreen — điều hướng', () {
    testWidgets('bấm hàng Người dùng → /admin/users', (tester) async {
      final router = adminHomeRouter();
      await pumpAdminHome(tester, router: router);
      await tester.pumpAndSettle();

      final row = find.text('Người dùng');
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/admin/users');
      expect(find.text('ADMIN_USERS_MARKER'), findsOneWidget);
    });

    testWidgets('bấm Từ vựng → /admin/vocab', (tester) async {
      final router = adminHomeRouter();
      await pumpAdminHome(tester, router: router);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Từ vựng'));
      await tester.tap(find.text('Từ vựng'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/vocab');
      expect(find.text('ADMIN_VOCAB_MARKER'), findsOneWidget);
    });

    testWidgets('bấm Chủ đề → /admin/topics', (tester) async {
      final router = adminHomeRouter();
      await pumpAdminHome(tester, router: router);
      await tester.pumpAndSettle();

      // Hàng 'Chủ đề' nằm cuối ListView (lazy) → cuộn tới rồi bấm.
      await tester.scrollUntilVisible(
        find.text('Chủ đề'),
        200,
        scrollable: find.byType(Scrollable),
      );
      await tester.tap(find.text('Chủ đề'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/topics');
      expect(find.text('ADMIN_TOPICS_MARKER'), findsOneWidget);
    });

    testWidgets('không tràn ở 360×640, chữ 1.3x', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpAdminHome(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
