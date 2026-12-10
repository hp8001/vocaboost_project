import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/router/app_router.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/main.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_reminder.dart';

UserProfile _profile({
  String uid = 'u1',
  String role = 'learner',
  bool isDisabled = false,
}) {
  final now = DateTime.now().toUtc();
  return UserProfile(
    uid: uid,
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

Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  SharedPreferences prefs,
  FakeAuthRepository repo,
) async {
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authRepositoryProvider.overrideWithValue(repo),
      reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
      reminderCoordinatorProvider.overrideWithValue(FakeReminderCoordinator()),
      remindersEnabledProvider.overrideWith(() => ConstRemindersEnabled(true)),
      reminderPermissionAskedProvider.overrideWith(() => ConstReminderPermissionAsked(true)),
      firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const VocaBoostApp()),
  );
  // Đảm bảo các provider (GoRouter/authState...) đã subscribe stream trước khi
  // emit uid/profile — tránh mất event trên broadcast controller.
  await tester.pump();
  return container;
}

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  group('P4-fix3 — chính sách cache không đối xứng (fromCache)', () {
    testWidgets('cache learner(false) không có server (offline) -> /home, không signOut',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(), fromCache: true);
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/home');
      expect(repo.signOutCalls, 0);
    });

    testWidgets('cache isDisabled=true rồi server false -> không signOut, kết thúc /home',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(isDisabled: true), fromCache: true);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/');
      expect(repo.signOutCalls, 0);

      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
      expect(repo.signOutCalls, 0);
    });

    testWidgets(
        'cache learner(false) rồi server isDisabled=true -> signOut đúng 1 lần + SnackBar',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(), fromCache: true);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');

      repo.emitProfile(_profile(isDisabled: true));
      await tester.pumpAndSettle();
      expect(repo.signOutCalls, 1);
      expect(find.text('Tài khoản đã bị vô hiệu hóa'), findsOneWidget);
      expect(router.state.matchedLocation, '/login');

      // Phát lại disabled (vẫn bị khóa) -> không đếm thêm lần signOut.
      repo.emitProfile(_profile(isDisabled: true));
      await tester.pumpAndSettle();
      expect(repo.signOutCalls, 1);
    });

    testWidgets(
        'cache admin -> Splash, không bao giờ thấy /admin thoáng qua; server learner -> /home; server admin -> /admin',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);
      final visited = <String>[];
      router.routerDelegate.addListener(() {
        final loc = router.state.matchedLocation;
        if (!visited.contains(loc)) visited.add(loc);
      });

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'), fromCache: true);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/');
      expect(visited, isNot(contains('/admin')));

      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
      expect(visited, isNot(contains('/admin')));

      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');
    });

    testWidgets('cache null (doc chưa có) -> Splash; server có doc -> /home',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(null, fromCache: true);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/');

      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
    });

    testWidgets(
        'đang ở /topics, phát snapshot fromCache=true cùng dữ liệu -> route giữ nguyên',
        (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');

      router.go('/topics');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');

      repo.emitProfile(_profile(), fromCache: true);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');
      expect(repo.signOutCalls, 0);
    });

    testWidgets('chỉ cache isDisabled=true và không có server -> ở Splash, không signOut',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(isDisabled: true), fromCache: true);
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/');
      expect(repo.signOutCalls, 0);
    });
  });
}
