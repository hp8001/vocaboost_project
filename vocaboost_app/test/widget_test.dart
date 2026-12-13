import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vocaboost_app/features/admin/presentation/providers/admin_providers.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/home_screen.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/main.dart';

import 'helpers/fake_admin_repositories.dart';
import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_reminder.dart';

UserProfile _profile({String role = 'learner', bool isDisabled = false}) {
  final now = DateTime.now().toUtc();
  return UserProfile(
    uid: 'u1',
    displayName: 'Minh',
    email: 'minh@example.com',
    role: role,
    level: 1,
    totalXP: 0,
    currentStreak: 0,
    longestStreak: 0,
    weeklyXP: 0,
    weeklyXPResetAt: now,
    totalWordsLearned: 0,
    dailyGoal: 10,
    isDisabled: isDisabled,
    createdAt: now,
  );
}

Widget _app(SharedPreferences prefs, FakeAuthRepository repo) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authRepositoryProvider.overrideWithValue(repo),
      reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
      reminderCoordinatorProvider.overrideWithValue(FakeReminderCoordinator()),
      remindersEnabledProvider.overrideWith(() => ConstRemindersEnabled(true)),
      reminderPermissionAskedProvider.overrideWith(() => ConstReminderPermissionAsked(true)),
      // P12-1: AdminHome thật đọc thống kê qua admin providers → dùng fake
      // để test không đụng Firebase thật.
      adminStatsRepositoryProvider.overrideWithValue(FakeAdminStatsRepository()),
      adminUserRepositoryProvider.overrideWithValue(FakeAdminUserRepository()),
    ],
    child: const VocaBoostApp(),
  );
}

Future<void> _pumpApp(
  WidgetTester tester,
  SharedPreferences prefs,
  FakeAuthRepository repo,
) async {
  await tester.pumpWidget(_app(prefs, repo));
  // Đảm bảo các provider (authState...) đã subscribe stream trước khi emit.
  await tester.pump();
}

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets('người dùng mới chưa xem onboarding -> /onboarding', (tester) async {
    final repo = FakeAuthRepository();
    await _pumpApp(tester, prefs, repo);
    repo.emitUid(null);
    await tester.pumpAndSettle();
    expect(find.text('Học từ mới mỗi ngày'), findsOneWidget);
    expect(find.text('Bỏ qua'), findsOneWidget);
  });

  testWidgets('đã xem onboarding & chưa đăng nhập -> /login', (tester) async {
    prefs.setBool('onboarding_seen', true);
    final repo = FakeAuthRepository();
    await _pumpApp(tester, prefs, repo);
    repo.emitUid(null);
    await tester.pumpAndSettle();
    expect(find.text('Đăng nhập'), findsWidgets);
    expect(find.text('Tiếp tục với Google'), findsOneWidget);
  });

  testWidgets('learner đã đăng nhập -> /home', (tester) async {
    final repo = FakeAuthRepository();
    await _pumpApp(tester, prefs, repo);
    repo.emitUid('u1');
    await tester.pump();
    repo.emitProfile(_profile());
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('admin đã đăng nhập -> /admin', (tester) async {
    final repo = FakeAuthRepository();
    await _pumpApp(tester, prefs, repo);
    repo.emitUid('u1');
    await tester.pump();
    repo.emitProfile(_profile(role: 'admin'));
    await tester.pumpAndSettle();
    // AdminHome thật (P12-1): hiện thanh tiêu đề 'Quản trị' + thẻ thống kê.
    expect(find.text('Quản trị'), findsOneWidget);
    expect(find.text('Tổng người dùng'), findsOneWidget);
  });

  testWidgets('tài khoản bị khóa -> về /login + signOut', (tester) async {
    final repo = FakeAuthRepository();
    await _pumpApp(tester, prefs, repo);
    repo.emitUid('u1');
    await tester.pump();
    repo.emitProfile(_profile(isDisabled: true));
    await tester.pump();
    expect(repo.signOutCalls, 1);
    expect(find.text('Đăng nhập'), findsWidgets);
  });
}