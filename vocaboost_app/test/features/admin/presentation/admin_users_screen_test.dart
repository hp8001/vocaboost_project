import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/admin/domain/admin_user_summary.dart';
import 'package:vocaboost_app/features/admin/presentation/providers/admin_providers.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_users_screen.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';

import '../../../helpers/fake_admin_repositories.dart';
import '../../../helpers/fake_auth_repository.dart';

final _defaultLast = DateTime.utc(2026, 11, 27, 17, 0); // 28/11/2026 VN

/// Sentinel để phân biệt "không truyền" (dùng ngày mặc định) với "truyền null".
const Object _forceNullLast = Object();

AdminUserSummary _summary(
  String uid, {
  String name = '',
  String email = '',
  String role = 'learner',
  int totalXP = 380,
  int currentStreak = 7,
  Object? lastStudyDate = _forceNullLast,
  bool isDisabled = false,
}) =>
    AdminUserSummary(
      uid: uid,
      displayName: name,
      email: email,
      role: role,
      totalXP: totalXP,
      currentStreak: currentStreak,
      lastStudyDate: identical(lastStudyDate, _forceNullLast)
          ? _defaultLast
          : lastStudyDate as DateTime?,
      isDisabled: isDisabled,
    );

UserProfile _selfProfile() => UserProfile(
      uid: 'me',
      displayName: 'Quản trị viên',
      email: 'admin@example.com',
      role: 'learner',
      level: 1,
      totalXP: 0,
      currentStreak: 0,
      longestStreak: 0,
      weeklyXP: 0,
      weeklyXPResetAt: DateTime.utc(2026, 1, 1),
      totalWordsLearned: 0,
      dailyGoal: 10,
      isDisabled: false,
      createdAt: DateTime.utc(2026, 1, 1),
    );

GoRouter usersRouter() => GoRouter(
      initialLocation: '/admin/users',
      routes: [
        GoRoute(
          path: '/admin/users',
          builder: (_, _) => const AdminUsersScreen(),
        ),
        GoRoute(
          path: '/admin',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('ADMIN_MARKER'))),
        ),
      ],
    );

Future<void> pumpUsers(
  WidgetTester tester, {
  FakeAdminUserRepository? repo,
  GoRouter? router,
  DateTime Function()? now,
}) async {
  final r = router ?? usersRouter();
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        authStateProvider.overrideWith((ref) => Stream.value('me')),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(_selfProfile()),
        ),
        adminUserRepositoryProvider.overrideWithValue(
          repo ?? FakeAdminUserRepository(),
        ),
        adminStatsRepositoryProvider.overrideWithValue(FakeAdminStatsRepository()),
        nowProvider.overrideWithValue(now ?? () => defaultAdminNow),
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

Future<void> openDetail(WidgetTester tester, String name) async {
  final row = find.text(name);
  await tester.ensureVisible(row);
  await tester.tap(row);
  await tester.pumpAndSettle();
}

void main() {
  group('AdminUsersScreen — trạng thái', () {
    testWidgets('loading → vòng quay tải rồi hiện danh sách', (tester) async {
      final gate = Completer<void>();
      final repo = FakeAdminUserRepository(users: [_summary('u1', name: 'Nguyễn An')])
        ..fetchGate = gate;
      await pumpUsers(tester, repo: repo);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Nguyễn An'), findsOneWidget);
    });

    testWidgets('empty → "Chưa có người dùng."', (tester) async {
      await pumpUsers(tester, repo: FakeAdminUserRepository());
      await tester.pumpAndSettle();
      expect(find.text('Chưa có người dùng.'), findsOneWidget);
    });

    testWidgets('error → thông báo + Thử lại hoạt động', (tester) async {
      final repo = FakeAdminUserRepository()..errorToThrow = Exception('boom');
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      expect(find.text('Không thể tải danh sách.'), findsOneWidget);

      repo.errorToThrow = null;
      repo.users.add(_summary('u1', name: 'Nguyễn An'));
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Nguyễn An'), findsOneWidget);
    });

    testWidgets('hiện tên/email/chip trạng thái', (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An', email: 'an@example.com'),
        _summary('u2', name: 'Trần Bình', email: 'binh@example.com', isDisabled: true),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();

      expect(find.text('Nguyễn An'), findsOneWidget);
      expect(find.text('an@example.com'), findsOneWidget);
      expect(find.text('Trần Bình'), findsOneWidget);
      expect(find.text('Hoạt động'), findsOneWidget);
      expect(find.text('Đã khóa'), findsOneWidget);
    });

    testWidgets('displayName rỗng → dùng email làm tên', (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', email: 'noi@example.com'),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      expect(find.text('noi@example.com'), findsOneWidget);
    });

    testWidgets('tìm kiếm lọc theo tên/email (client)', (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An', email: 'an@example.com'),
        _summary('u2', name: 'Trần Bình', email: 'binh@example.com'),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('userSearchField')), 'an');
      await tester.pump();
      expect(find.text('Nguyễn An'), findsOneWidget);
      expect(find.text('Trần Bình'), findsNothing);

      await tester.enterText(find.byKey(const Key('userSearchField')), 'BinH');
      await tester.pump();
      expect(find.text('Trần Bình'), findsOneWidget);
      expect(find.text('Nguyễn An'), findsNothing);

      await tester.enterText(find.byKey(const Key('userSearchField')), '');
      await tester.pump();
      expect(find.text('Nguyễn An'), findsOneWidget);
      expect(find.text('Trần Bình'), findsOneWidget);
    });

    testWidgets('không khớp tìm kiếm → thông báo riêng', (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An'),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('userSearchField')), 'zzz');
      await tester.pump();
      expect(find.text('Không tìm thấy người dùng phù hợp.'), findsOneWidget);
    });
  });
  group('AdminUsersScreen — chi tiết (bottom sheet)', () {
    testWidgets('hiện đầy đủ thông tin chi tiết', (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An', email: 'an@example.com', totalXP: 380, currentStreak: 7),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();

      await openDetail(tester, 'Nguyễn An');

      // Email xuất hiện ở cả dòng danh sách (nền) lẫn header bottom sheet.
      expect(find.text('an@example.com'), findsNWidgets(2));
      expect(find.text('Vai trò'), findsOneWidget);
      expect(find.text('Học viên'), findsOneWidget);
      expect(find.text('Cấp độ'), findsOneWidget);
      expect(find.text('3'), findsWidgets); // LevelCalculator từ totalXP 380
      expect(find.text('Tổng XP'), findsOneWidget);
      expect(find.text('380'), findsOneWidget);
      expect(find.text('Chuỗi ngày học'), findsOneWidget);
      expect(find.text('7 ngày'), findsOneWidget);
      expect(find.text('Học gần nhất'), findsOneWidget);
      expect(find.text('28/11/2026'), findsOneWidget);
      expect(find.text('Đóng'), findsOneWidget);
    });

    testWidgets('lastStudyDate null → "Chưa học"', (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An', lastStudyDate: null),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      await openDetail(tester, 'Nguyễn An');
      expect(find.text('Chưa học'), findsOneWidget);
    });

    testWidgets('role admin → ẩn công tắc, hiện chữ cảnh báo', (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An', role: 'admin'),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      await openDetail(tester, 'Nguyễn An');

      expect(find.text('Không thể khóa tài khoản quản trị.'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('tài khoản của chính mình → ẩn công tắc', (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('me', name: 'Quản trị viên'),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      await openDetail(tester, 'Quản trị viên');

      expect(find.text('Không thể khóa tài khoản quản trị.'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('learner khác → hiện công tắc', (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An'),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      await openDetail(tester, 'Nguyễn An');
      expect(find.byType(Switch), findsOneWidget);
    });
  });
  group('AdminUsersScreen — khóa/mở khóa', () {
    testWidgets('khóa thành công → SnackBar + switch bật + danh sách cập nhật',
        (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An'),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      await openDetail(tester, 'Nguyễn An');

      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(repo.setDisabledCalls, 1);
      expect(repo.setDisabledLog, [('u1', true)]);
      expect(find.text('Đã khóa tài khoản.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      await settleSnackBar(tester);

      // Đóng sheet → dòng danh sách đổi chip sang "Đã khóa".
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(find.text('Đã khóa'), findsOneWidget);
    });

    testWidgets('mở khóa thành công → SnackBar "Đã mở khóa tài khoản."',
        (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An', isDisabled: true),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      await openDetail(tester, 'Nguyễn An');

      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(repo.setDisabledLog, [('u1', false)]);
      expect(find.text('Đã mở khóa tài khoản.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await settleSnackBar(tester);
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(find.text('Hoạt động'), findsOneWidget);
    });

    testWidgets('lỗi ghi → SnackBar lỗi + công tắc về giá trị cũ',
        (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An'),
      ])
        ..setDisabledErrorToThrow = Exception('boom');
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      await openDetail(tester, 'Nguyễn An');

      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(find.text('Không thể cập nhật. Vui lòng thử lại.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(repo.setDisabledCalls, 1);
      await settleSnackBar(tester);
    });

    testWidgets('hết giờ ghi → SnackBar cảnh báo + công tắc về giá trị cũ',
        (tester) async {
      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An'),
      ])
        ..setDisabledGate = Completer<void>();
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      await openDetail(tester, 'Nguyễn An');

      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pump();
      // Đẩy đồng hồ qua writeTimeout (8s) để TimeoutException xảy ra.
      await tester.pump(const Duration(seconds: 8));
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Chưa nhận được xác nhận từ máy chủ. '
            'Hãy kiểm tra kết nối rồi tải lại danh sách.'),
        findsOneWidget,
      );
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await settleSnackBar(tester);
    });
  });
  group('AdminUsersScreen — giới hạn danh sách & overflow', () {
    testWidgets('đủ 200 tài khoản → hiện dòng "tối đa 200"', (tester) async {
      final users = List.generate(
        200,
        (i) => _summary('u$i', name: 'Người $i', email: 'u$i@example.com'),
      );
      final repo = FakeAdminUserRepository(users: users);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();

      final notice = find.text('Hiển thị tối đa 200 tài khoản mới nhất.');
      // ListView lazy: cuộn dần tới khi thấy dòng chú thích.
      // (Không dùng scrollUntilVisible vì có nhiều Scrollable trong tree.)
      for (var i = 0; i < 50 && !tester.any(notice); i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pump();
      }
      expect(notice, findsOneWidget);
    });

    testWidgets('không tràn ở 360×640, chữ 1.3x, bàn phím mở', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetViewInsets);

      final repo = FakeAdminUserRepository(users: [
        _summary('u1', name: 'Nguyễn An', email: 'an@example.com'),
        _summary('u2', name: 'Trần Bình', email: 'binh@example.com'),
      ]);
      await pumpUsers(tester, repo: repo);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byKey(const Key('userSearchField')), 'an');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('adminUsersProvider autoDispose', () {
    test('không giữ dữ liệu giữa các lần theo dõi (build lại khi hết listener)',
        () async {
      final repo = FakeAdminUserRepository(users: [_summary('u1')]);
      final container = ProviderContainer(
        overrides: [
          adminUserRepositoryProvider.overrideWithValue(repo),
          nowProvider.overrideWithValue(() => defaultAdminNow),
        ],
      );
      addTearDown(container.dispose);

      // Listen giữ sống → build lần 1.
      final sub = container.listen(adminUsersProvider, (_, _) {});
      await container.read(adminUsersProvider.future);
      expect(repo.fetchCalls, 1);
      expect(container.read(adminUsersProvider).value, hasLength(1));

      // Ngừng listen → autoDispose giải phóng.
      sub.close();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Lần đọc sau phải build lại (không dùng cache cũ).
      await container.read(adminUsersProvider.future);
      expect(repo.fetchCalls, 2);
      expect(container.read(adminUsersProvider).value, hasLength(1));
    });
  });
}
