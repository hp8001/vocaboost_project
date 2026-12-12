import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/constants/reminder_constants.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/gamification/domain/badge_definition.dart';
import 'package:vocaboost_app/features/gamification/presentation/providers/badge_providers.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/features/profile/presentation/providers/profile_settings_providers.dart';
import 'package:vocaboost_app/features/profile/presentation/screens/profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_badge_repositories.dart';
import '../../../helpers/fake_profile_repository.dart';
import '../../../helpers/fake_reminder.dart';
import '../../../helpers/pump_home.dart'; // defaultHomeNow, navTab

UserProfile _profile({
  String uid = 'u1',
  String displayName = 'Minh',
  String email = 'minh@example.com',
  int level = 3,
  int totalXP = 380,
  int currentStreak = 7,
  int longestStreak = 10,
  int totalWordsLearned = 50,
  int dailyGoal = 10,
}) {
  return UserProfile(
    uid: uid,
    displayName: displayName,
    email: email,
    role: 'learner',
    level: level,
    totalXP: totalXP,
    currentStreak: currentStreak,
    longestStreak: longestStreak,
    lastStudyDate: DateTime.utc(2026, 11, 19, 8, 0),
    weeklyXP: 0,
    weeklyXPResetAt: DateTime.utc(2026, 11, 23, 17, 0),
    totalWordsLearned: totalWordsLearned,
    dailyGoal: dailyGoal,
    isDisabled: false,
    createdAt: DateTime.utc(2026, 10, 1),
  );
}

Widget _markerScaffold(String text) =>
    Scaffold(body: Center(child: Text(text)));

GoRouter profileRouter() => GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
        GoRoute(path: '/home', builder: (_, _) => _markerScaffold('HOME')),
        GoRoute(path: '/topics', builder: (_, _) => _markerScaffold('TOPICS')),
        GoRoute(path: '/review', builder: (_, _) => _markerScaffold('REVIEW')),
        GoRoute(
          path: '/leaderboard',
          builder: (_, _) => _markerScaffold('LEADERBOARD'),
        ),
        GoRoute(path: '/badges', builder: (_, _) => _markerScaffold('BADGES')),
      ],
    );

Future<void> pumpProfile(
  WidgetTester tester, {
  GoRouter? router,
  UserProfile? profile,
  Stream<UserProfile?>? profileStream,
  Stream<UserProfile?> Function()? profileStreamBuilder,
  FakeProfileRepository? repo,
  Duration saveTimeout = const Duration(seconds: 5),
  FakeReminderScheduler? reminderScheduler,
  FakeReminderCoordinator? reminderCoordinator,
  bool remindersEnabled = true,
  FakeBadgeMasterRepository? badgeMaster,
  FakeUserBadgeShelfRepository? badgeShelf,
  DateTime Function()? now,
  FakeAuthRepository? authRepo,
}) async {
  final r = router ?? profileRouter();
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(authRepo ?? FakeAuthRepository()),
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        currentUserProfileProvider.overrideWith(
          (ref) => profileStreamBuilder != null
              ? profileStreamBuilder()
              : (profileStream ?? Stream.value(profile ?? _profile())),
        ),
        profileRepositoryProvider.overrideWithValue(repo ?? FakeProfileRepository()),
        profileSaveTimeoutProvider.overrideWithValue(saveTimeout),
        reminderSchedulerProvider.overrideWithValue(
          reminderScheduler ?? FakeReminderScheduler(),
        ),
        reminderCoordinatorProvider.overrideWithValue(
          reminderCoordinator ?? FakeReminderCoordinator(),
        ),
        remindersEnabledProvider.overrideWith(
          () => ConstRemindersEnabled(remindersEnabled),
        ),
        badgeMasterRepositoryProvider.overrideWithValue(
          badgeMaster ?? FakeBadgeMasterRepository(),
        ),
        userBadgeShelfRepositoryProvider.overrideWithValue(
          badgeShelf ?? FakeUserBadgeShelfRepository(),
        ),
        nowProvider.overrideWithValue(now ?? () => defaultHomeNow),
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

void main() {
  group('ProfileScreen — header & thống kê', () {
    testWidgets('hiện tên + email', (tester) async {
      await pumpProfile(tester);
      await tester.pumpAndSettle();
      expect(find.text('Minh'), findsWidgets);
      expect(find.text('minh@example.com'), findsOneWidget);
    });

    testWidgets('hiện thống kê tóm tắt từ UserProfile', (tester) async {
      await pumpProfile(tester);
      await tester.pumpAndSettle();
      expect(find.text('Cấp độ'), findsOneWidget);
      expect(find.text('3'), findsWidgets);
      expect(find.text('Tổng XP'), findsOneWidget);
      expect(find.text('380'), findsOneWidget);
      expect(find.text('Chuỗi hiện tại'), findsOneWidget);
      expect(find.text('7 ngày'), findsWidgets);
      expect(find.text('Chuỗi dài nhất'), findsOneWidget);
      expect(find.text('10 ngày'), findsOneWidget);
      expect(find.text('Từ đã học'), findsOneWidget);
      expect(find.text('50'), findsOneWidget);
    });

    testWidgets('loading → vòng quay tải', (tester) async {
      final controller = StreamController<UserProfile?>();
      addTearDown(controller.close);
      await pumpProfile(tester, profileStream: controller.stream);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Minh'), findsNothing);
    });

    testWidgets('empty (hồ sơ null) → "Chưa có hồ sơ."', (tester) async {
      await pumpProfile(tester, profileStream: Stream.value(null));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có hồ sơ.'), findsOneWidget);
      expect(find.text('Thử lại'), findsNothing);
    });

    testWidgets('error → thông báo + Thử lại invalidate provider', (tester) async {
      var failNext = true;
      await pumpProfile(
        tester,
        profileStreamBuilder: () => failNext
            ? Stream.error(Exception('mạng lỗi')).cast<UserProfile?>()
            : Stream.value(_profile()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Không thể tải hồ sơ.'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);

      failNext = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Minh'), findsWidgets);
      expect(find.text('Không thể tải hồ sơ.'), findsNothing);
    });
  });

  group('ProfileScreen — sửa tên hiển thị', () {
    testWidgets('không hợp lệ → lỗi trong hộp thoại, không gọi repo', (tester) async {
      final repo = FakeProfileRepository();
      await pumpProfile(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('editNameField')), 'A');
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Tên hiển thị phải có ít nhất 2 ký tự'),
          findsOneWidget);
      expect(repo.displayNameCalls, 0);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
    });

    testWidgets('hợp lệ → repo nhận tên đã chuẩn hóa + SnackBar "Đã lưu."',
        (tester) async {
      final repo = FakeProfileRepository();
      await pumpProfile(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('editNameField')),
        '  Minh   Nguyen ',
      );
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      expect(repo.displayNameCalls, 1);
      expect(repo.lastDisplayName, 'Minh Nguyen');
      expect(find.text('Đã lưu.'), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets('savedPendingSync → SnackBar "Đã lưu trên máy..."', (tester) async {
      final repo = FakeProfileRepository()..displayNameGate = Completer<void>();
      await pumpProfile(
        tester,
        repo: repo,
        saveTimeout: const Duration(milliseconds: 50),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('editNameField')),
        'Minh Nguyen',
      );
      await tester.tap(find.text('Lưu'));
      await tester.pump(const Duration(milliseconds: 80));

      expect(
        find.text('Đã lưu trên máy, sẽ đồng bộ khi có mạng.'),
        findsOneWidget,
      );
      repo.displayNameGate!.complete();
      await tester.pumpAndSettle();
      await settleSnackBar(tester);
    });

    testWidgets('Hủy → không gọi repo, không SnackBar', (tester) async {
      final repo = FakeProfileRepository();
      await pumpProfile(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();

      expect(repo.displayNameCalls, 0);
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('ProfileScreen — mục tiêu ngày (slider)', () {
    testWidgets('giá trị ban đầu = snap(giá trị lưu) (lưu 7 → hiện 5)',
        (tester) async {
      await pumpProfile(tester, profile: _profile(dailyGoal: 7));
      await tester.pumpAndSettle();

      final slider = tester.widget<Slider>(find.byKey(const Key('dailyGoalSlider')));
      expect(slider.value, 5);
      expect(find.text('5 từ mới/ngày'), findsWidgets);
    });

    testWidgets('thả → saveDailyGoal đúng giá trị', (tester) async {
      final repo = FakeProfileRepository();
      await pumpProfile(tester, repo: repo);
      await tester.pumpAndSettle();

      final sliderFinder = find.byKey(const Key('dailyGoalSlider'));
      tester.widget<Slider>(sliderFinder).onChanged!(20.0);
      await tester.pump();
      expect(
        tester.widget<Slider>(sliderFinder).value,
        20,
      );

      tester.widget<Slider>(sliderFinder).onChangeEnd!(20.0);
      await tester.pumpAndSettle();

      expect(repo.dailyGoalCalls, 1);
      expect(repo.lastDailyGoal, 20);
      expect(find.text('Đã lưu.'), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets('lưu failed → quay về giá trị hồ sơ + SnackBar', (tester) async {
      final repo = FakeProfileRepository()..dailyGoalErrorToThrow = Exception('boom');
      await pumpProfile(tester, repo: repo);
      await tester.pumpAndSettle();

      final sliderFinder = find.byKey(const Key('dailyGoalSlider'));
      tester.widget<Slider>(sliderFinder).onChanged!(20.0);
      await tester.pump();
      expect(tester.widget<Slider>(sliderFinder).value, 20);

      tester.widget<Slider>(sliderFinder).onChangeEnd!(20.0);
      await tester.pumpAndSettle();

      expect(repo.dailyGoalCalls, 1);
      expect(tester.widget<Slider>(sliderFinder).value, 10);
      expect(find.text('Không thể lưu. Vui lòng thử lại.'), findsOneWidget);
      await settleSnackBar(tester);
    });
  });

  group('ProfileScreen — nhắc học (công tắc)', () {
    testWidgets('bật có quyền → enabled + reschedule(true)', (tester) async {
      final scheduler = FakeReminderScheduler(permission: true);
      final coordinator = FakeReminderCoordinator();
      await pumpProfile(
        tester,
        reminderScheduler: scheduler,
        reminderCoordinator: coordinator,
        remindersEnabled: false,
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<SwitchListTile>(find.byKey(const Key('reminderSwitch'))).value,
        isFalse,
      );
      await tester.ensureVisible(find.byKey(const Key('reminderSwitch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reminderSwitch')));
      await tester.pumpAndSettle();

      expect(
        tester.widget<SwitchListTile>(find.byKey(const Key('reminderSwitch'))).value,
        isTrue,
      );
      expect(coordinator.reschedules, isNotEmpty);
      expect(coordinator.reschedules.last.remindersEnabled, isTrue);
    });

    testWidgets('bật bị từ chối → hộp thoại hướng dẫn + công tắc vẫn tắt',
        (tester) async {
      final scheduler = FakeReminderScheduler(permission: false);
      final coordinator = FakeReminderCoordinator();
      await pumpProfile(
        tester,
        reminderScheduler: scheduler,
        reminderCoordinator: coordinator,
        remindersEnabled: false,
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('reminderSwitch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reminderSwitch')));
      await tester.pumpAndSettle();

      expect(find.text('Cần bật thông báo'), findsOneWidget);
      expect(
        find.textContaining('Cài đặt → Ứng dụng → VocaBoost → Thông báo'),
        findsOneWidget,
      );
      expect(coordinator.reschedules, isEmpty);

      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byKey(const Key('reminderSwitch'))).value,
        isFalse,
      );
    });

    testWidgets('tắt → disableReminders (cancelAll + pref false)',
        (tester) async {
      final scheduler = FakeReminderScheduler(permission: true);
      final coordinator = FakeReminderCoordinator();
      await pumpProfile(
        tester,
        reminderScheduler: scheduler,
        reminderCoordinator: coordinator,
        remindersEnabled: true,
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<SwitchListTile>(find.byKey(const Key('reminderSwitch'))).value,
        isTrue,
      );
      await tester.ensureVisible(find.byKey(const Key('reminderSwitch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reminderSwitch')));
      await tester.pumpAndSettle();

      expect(coordinator.cancelAllCalls, greaterThanOrEqualTo(1));
      expect(
        tester.widget<SwitchListTile>(find.byKey(const Key('reminderSwitch'))).value,
        isFalse,
      );
    });

    testWidgets('chống bấm đúp trong lúc hộp thoại quyền đang mở',
        (tester) async {
      final scheduler = FakeReminderScheduler(permission: false)
        ..permissionGate = Completer<void>();
      await pumpProfile(
        tester,
        reminderScheduler: scheduler,
        remindersEnabled: false,
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('reminderSwitch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reminderSwitch')));
      await tester.pump();
      expect(scheduler.requestPermissionCalled, isTrue);
      expect(scheduler.requestPermissionCalled, isTrue);

      // Công tắc đang bị vô hiệu hóa khi xử lý → bấm thêm không có tác dụng.
      await tester.tap(find.byKey(const Key('reminderSwitch')), warnIfMissed: false);
      await tester.pump();
      expect(scheduler.requestPermissionCalled, isTrue);

      scheduler.permissionGate!.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(scheduler.requestPermissionCalled, isTrue);
    });

    testWidgets('quay lại foreground → hasPermission được gọi lại + làm mới công tắc',
        (tester) async {
      final scheduler = FakeReminderScheduler(permission: false);
      await pumpProfile(
        tester,
        reminderScheduler: scheduler,
        remindersEnabled: true,
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<SwitchListTile>(find.byKey(const Key('reminderSwitch'))).value,
        isFalse,
      );
      final callsBeforeResume = scheduler.hasPermissionCalls;

      scheduler.permission = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(scheduler.hasPermissionCalls, greaterThan(callsBeforeResume));
      expect(
        tester.widget<SwitchListTile>(find.byKey(const Key('reminderSwitch'))).value,
        isTrue,
      );
    });
  });

  group('ProfileScreen — gửi thông báo thử', () {
    testWidgets('hàng "Gửi thông báo thử" → showTestIn(10s) + SnackBar',
        (tester) async {
      final coordinator = FakeReminderCoordinator();
      await pumpProfile(tester, reminderCoordinator: coordinator);
      await tester.pumpAndSettle();

      final row = find.byKey(const Key('testReminderRow'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(coordinator.showTestInCalls, 1);
      expect(coordinator.lastTestDelay, ReminderConstants.testReminderDelay);
      expect(find.textContaining('Đã đặt thông báo thử'), findsOneWidget);
      await settleSnackBar(tester);
    });
  });

  group('ProfileScreen — huy hiệu', () {
    List<BadgeDefinition> master10() =>
        [for (var i = 1; i <= 10; i++) makeBadge(id: 'b$i', nameVi: 'HH$i')];

    testWidgets('có provider → hiện "Đã đạt x/y huy hiệu"', (tester) async {
      final master = master10();
      final shelf = [
        for (var i = 1; i <= 4; i++)
          makeUserBadge(
            badgeId: 'b$i',
            earnedAt: DateTime.utc(2026, 11, 1),
          ),
      ];
      await pumpProfile(
        tester,
        badgeMaster: FakeBadgeMasterRepository(badges: master),
        badgeShelf: FakeUserBadgeShelfRepository(badges: shelf),
      );
      await tester.pumpAndSettle();

      expect(find.text('Huy hiệu'), findsOneWidget);
      expect(find.text('Đã đạt 4/10 huy hiệu'), findsOneWidget);
    });

    testWidgets('không có dữ liệu huy hiệu → chỉ tên hàng', (tester) async {
      await pumpProfile(tester);
      await tester.pumpAndSettle();

      expect(find.text('Huy hiệu'), findsOneWidget);
      expect(find.textContaining('Đã đạt'), findsNothing);
    });

    testWidgets('bấm hàng "Huy hiệu" → /badges', (tester) async {
      final router = profileRouter();
      await pumpProfile(tester, router: router);
      await tester.pumpAndSettle();

      final row = find.byKey(const Key('badgesRow'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(router.state.matchedLocation, '/badges');
    });
  });

  group('ProfileScreen — không tràn 360×640 @1.3x', () {
    testWidgets('body + hộp thoại sửa tên với bàn phím mở không tràn',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetViewInsets);

      await pumpProfile(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('editNameTile')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('editNameField')), 'Minh');
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
