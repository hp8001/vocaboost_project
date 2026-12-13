import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/router/app_router.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_topic_form_screen.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_topics_screen.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_vocab_form_screen.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_vocab_screen.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_users_screen.dart';
import 'package:vocaboost_app/features/profile/presentation/screens/profile_screen.dart';
import 'package:vocaboost_app/main.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_reminder.dart';

UserProfile _profile({
  String uid = 'u1',
  String role = 'learner',
  bool isDisabled = false,
  int totalXP = 0,
}) {
  final now = DateTime.now().toUtc();
  return UserProfile(
    uid: uid,
    displayName: 'Minh',
    email: 'minh@example.com',
    role: role,
    level: 1,
    totalXP: totalXP,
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
  FakeAuthRepository repo, {
  bool useFakeFirestore = false,
}) async {
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authRepositoryProvider.overrideWithValue(repo),
      reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
      reminderCoordinatorProvider.overrideWithValue(FakeReminderCoordinator()),
      remindersEnabledProvider.overrideWith(() => ConstRemindersEnabled(true)),
      reminderPermissionAskedProvider.overrideWith(() => ConstReminderPermissionAsked(true)),
      if (useFakeFirestore)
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

  group('redirect theo auth + profile', () {
    testWidgets('chưa đăng nhập + chưa xem onboarding -> /onboarding',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);

      repo.emitUid(null);
      await tester.pumpAndSettle();

      expect(container.read(goRouterProvider).state.matchedLocation, '/onboarding');
      expect(find.text('Bỏ qua'), findsOneWidget);
    });

    testWidgets('chưa đăng nhập + đã xem onboarding -> /login',
        (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);

      repo.emitUid(null);
      await tester.pumpAndSettle();

      expect(container.read(goRouterProvider).state.matchedLocation, '/login');
      expect(find.text('Đăng nhập'), findsWidgets);
    });

    testWidgets('learner -> /home; admin -> /admin; learner mở /admin -> /home',
        (tester) async {
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');

      // admin
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');

      // learner mở /admin -> bị đưa về /home
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      router.go('/admin');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
    });

    testWidgets('đăng xuất khi đang ở /topics -> /login', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();

      router.go('/topics');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');

      repo.emitUid(null);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/login');
    });

    testWidgets('hồ sơ xuất hiện muộn sau đăng ký -> Splash rồi /home',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('new1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      repo.emitProfile(null); // doc chưa được tạo xong
      await tester.pump();
      expect(router.state.matchedLocation, '/');
      expect(find.text('VocaBoost'), findsOneWidget); // Splash

      repo.emitProfile(_profile(uid: 'new1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
      expect(container.read(currentUserProfileProvider).value, isNotNull);
    });

    testWidgets('isDisabled -> /login + signOut + SnackBar đúng 1 lần',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(isDisabled: true));
      await tester.pump();

      expect(repo.signOutCalls, 1);
      expect(find.text('Tài khoản đã bị vô hiệu hóa'), findsOneWidget);
      expect(router.state.matchedLocation, '/login');

      // Phát tiếp giá trị disabled khác (vd. XP đổi) -> không lặp signOut/SnackBar.
      repo.emitProfile(_profile(isDisabled: true, totalXP: 5));
      await tester.pump();
      expect(repo.signOutCalls, 1);
    });

    testWidgets('hồ sơ cập nhật XP khi đang ở /topics/x -> vẫn ở nguyên route',
        (tester) async {
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();

      router.go('/topics/family');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics/family');

      repo.emitProfile(_profile(totalXP: 999));
      await tester.pump();
      expect(router.state.matchedLocation, '/topics/family');
      expect(container.read(currentUserProfileProvider).value!.totalXP, 999);
    });

    testWidgets('đã có hồ sơ, lỗi thoáng qua/reload không rời route hiện tại',
        (tester) async {
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();

      router.go('/topics/family');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics/family');

      // Lỗi thoáng qua trên stream hồ sơ (AsyncValue vẫn giữ giá trị cũ cùng uid).
      repo.emitProfileError(Exception('mạng lỗi thoáng qua'));
      await tester.pump();
      expect(router.state.matchedLocation, '/topics/family');

      // Reload (invalidate) cũng không đẩy ra Splash.
      container.invalidate(currentUserProfileProvider);
      await tester.pump();
      expect(router.state.matchedLocation, '/topics/family');
    });

    testWidgets('lỗi đọc hồ sơ khi chưa có hồ sơ -> Splash + "Thử lại" hoạt động',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfileError(Exception('Lỗi đọc hồ sơ test'));
      await tester.pump();

      expect(router.state.matchedLocation, '/');
      // P11-3: raw error không còn hiển thị (Việt hóa) — lỗi không phải
      // FirebaseException → thông báo chung.
      expect(
        find.text('Đã xảy ra lỗi khi tải hồ sơ. Vui lòng thử lại.'),
        findsOneWidget,
      );

      // Thử lại -> invalidate providers -> re-emit uid + profile.
      // Dùng pump có giới hạn (không pumpAndSettle) để tránh treo nếu còn spinner.
      await tester.tap(find.text('Thử lại'));
      await tester.pump(); // invalidations scheduled
      await tester.pump(); // cho phép providers resubscribe stream
      repo.emitUid('u1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      repo.emitProfile(_profile());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(router.state.matchedLocation, '/home');

      // Cho watchdog 12s của Splash chạy hết (nếu Splash chưa kịp bị gỡ
      // do timing transition của GoRouter) để không còn pending timer.
      await tester.pump(const Duration(seconds: 13));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets(
        'phát uid B khi chưa có hồ sơ của B -> ở Splash, không vào /admin hay /home',
        (tester) async {
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid('b1');
      await tester.pump();
      expect(router.state.matchedLocation, '/');

      router.go('/home');
      await tester.pump();
      expect(router.state.matchedLocation, '/');

      router.go('/admin');
      await tester.pump();
      expect(router.state.matchedLocation, '/');
    });

    testWidgets(
        'guard lệch uid: admin A đang ở /admin, phát uid B trực tiếp -> Splash rồi /home khi có hồ sơ B',
        (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      // A là admin, đã ready tại /admin (hồ sơ A nằm trong cache provider).
      repo.emitUid('a1');
      await tester.pump();
      repo.emitProfile(_profile(uid: 'a1', role: 'admin'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');

      // Chuyển sang B TRỰC TIẾP (không phát null ở giữa): hồ sơ A vẫn còn
      // trong cache nhưng lệch uid -> guard phải loại bỏ, không được giữ /admin.
      repo.emitUid('b1');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/');
      expect(router.state.matchedLocation, isNot('/admin'));

      // B (learner) có hồ sơ -> /home.
      repo.emitProfile(_profile(uid: 'b1'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
    });

    testWidgets(
        'đổi tài khoản: admin A đăng xuất, learner B đăng nhập -> không bao giờ tới /admin',
        (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      // Ghi lại lịch sử route (listener routerDelegate).
      final visited = <String>[];
      router.routerDelegate.addListener(() {
        final loc = router.state.matchedLocation;
        if (!visited.contains(loc)) visited.add(loc);
      });

      // A là admin.
      repo.emitUid('a1');
      await tester.pump();
      repo.emitProfile(_profile(uid: 'a1', role: 'admin'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');

      // A đăng xuất.
      repo.emitUid(null);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/login');

      // Reset lịch sử để assert riêng cho phiên của B.
      visited.clear();

      // B đăng nhập (learner).
      repo.emitUid('b1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      repo.emitProfile(_profile(uid: 'b1'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(router.state.matchedLocation, '/home');
      expect(visited, isNot(contains('/admin')));
    });
  });
  group('route /learn/:topicId', () {
    testWidgets('learner truy cập /learn/family được phép', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');

      router.go('/learn/family');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(router.state.matchedLocation, '/learn/family');
    });

    testWidgets('admin mở /learn/family bị đưa về /admin', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');

      router.go('/learn/family');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');
    });
  });

  group('route /profile', () {
    testWidgets('learner mở /profile → ProfileScreen', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');

      router.go('/profile');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/profile');
      expect(find.byType(ProfileScreen), findsOneWidget);
    });

    testWidgets('admin mở /profile bị đưa về /admin', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');

      router.go('/profile');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');
    });
  });

  group('route /admin/users', () {
    testWidgets('admin mở /admin/users → AdminUsersScreen', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');

      router.go('/admin/users');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/users');
      expect(find.byType(AdminUsersScreen), findsOneWidget);
    });

    testWidgets('learner mở /admin/users bị đưa về /home', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');

      router.go('/admin/users');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
    });

    testWidgets('chưa đăng nhập mở /admin/users → /login', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container = await _pumpApp(tester, prefs, repo);
      final router = container.read(goRouterProvider);

      repo.emitUid(null);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/login');

      router.go('/admin/users');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/login');
    });
  });

  group('route /admin/topics', () {
    testWidgets('admin mở /admin/topics → AdminTopicsScreen', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');

      router.go('/admin/topics');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/topics');
      expect(find.byType(AdminTopicsScreen), findsOneWidget);
    });

    testWidgets('admin mở /admin/topics/create → AdminTopicFormScreen',
        (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();

      router.go('/admin/topics/create');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/topics/create');
      expect(find.byType(AdminTopicFormScreen), findsOneWidget);
    });

    testWidgets('admin mở /admin/topics/edit/family → AdminTopicFormScreen',
        (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();

      router.go('/admin/topics/edit/family');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/topics/edit/family');
      expect(find.byType(AdminTopicFormScreen), findsOneWidget);
    });

    testWidgets('learner mở /admin/topics bị đưa về /home', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');

      router.go('/admin/topics');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
    });
  });

  group('route /admin/vocab', () {
    testWidgets('admin mở /admin/vocab → AdminVocabScreen', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');

      router.go('/admin/vocab');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/vocab');
      expect(find.byType(AdminVocabScreen), findsOneWidget);
    });

    testWidgets('admin mở /admin/vocab/create/family → AdminVocabFormScreen',
        (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();

      router.go('/admin/vocab/create/family');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/vocab/create/family');
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
    });

    testWidgets('admin mở /admin/vocab/edit/w1 → AdminVocabFormScreen',
        (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(role: 'admin'));
      await tester.pumpAndSettle();

      router.go('/admin/vocab/edit/w1');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/vocab/edit/w1');
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
    });

    testWidgets('learner mở /admin/vocab bị đưa về /home', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');

      router.go('/admin/vocab');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
    });
  });

}
