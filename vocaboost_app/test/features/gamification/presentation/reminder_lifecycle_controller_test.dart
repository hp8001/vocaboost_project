import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/gamification/presentation/providers/reminder_lifecycle_controller.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_reminder.dart';

void main() {
  late SharedPreferences prefs;
  late FakeAuthRepository repo;
  late FakeReminderScheduler scheduler;
  late FakeReminderCoordinator coordinator;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = FakeAuthRepository();
    scheduler = FakeReminderScheduler();
    coordinator = FakeReminderCoordinator();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(repo),
        reminderSchedulerProvider.overrideWithValue(scheduler),
        reminderCoordinatorProvider.overrideWithValue(coordinator),
      ],
    );
    addTearDown(container.dispose);
  });

  UserProfile profile({String uid = 'u1', bool isDisabled = false}) {
    final now = DateTime.now().toUtc();
    return UserProfile(
      uid: uid,
      displayName: 'Minh',
      email: 'minh@example.com',
      role: 'learner',
      level: 3,
      totalXP: 380,
      currentStreak: 7,
      longestStreak: 10,
      lastStudyDate: DateTime.utc(2026, 11, 19, 8, 0),
      weeklyXP: 0,
      weeklyXPResetAt: DateTime.utc(2026, 11, 23, 17, 0),
      totalWordsLearned: 50,
      dailyGoal: 10,
      isDisabled: isDisabled,
      createdAt: now.subtract(const Duration(days: 30)),
    );
  }

  ReminderLifecycleController ctrl() => container.read(reminderLifecycleControllerProvider);

  group('ReminderLifecycleController', () {
    test('đăng xuất (onAuthChanged(null)) → hủy lịch', () async {
      await ctrl().onAuthChanged(null);
      expect(coordinator.cancelAllCalls, 1);

      await ctrl().onAuthChanged('u1'); // không phải logout → không hủy thêm
      expect(coordinator.cancelAllCalls, 1);
    });

    test('onProfileChanged: cùng uid nhiều lần → reschedule đúng MỘT lần', () async {
      await ctrl().onProfileChanged(profile());
      await ctrl().onProfileChanged(profile());
      await ctrl().onProfileChanged(profile());

      expect(coordinator.rescheduleCalls, 1);
      expect(coordinator.reschedules.single.uid, 'u1');
      expect(coordinator.reschedules.single.remindersEnabled, isTrue);
    });

    test('onProfileChanged: uid khác → reschedule lại (chuyển tài khoản)', () async {
      await ctrl().onProfileChanged(profile());
      await ctrl().onProfileChanged(profile(uid: 'u2'));

      expect(coordinator.rescheduleCalls, 2);
      expect(coordinator.reschedules.last.uid, 'u2');
    });

    test('onProfileChanged: null / isDisabled → không reschedule', () async {
      await ctrl().onProfileChanged(null);
      await ctrl().onProfileChanged(profile(isDisabled: true));

      expect(coordinator.rescheduleCalls, 0);
    });

    test('enableReminders: đặt pref=true, xin quyền nếu chưa có, rồi reschedule', () async {
      scheduler
        ..permission = false
        ..grantOnRequest = true;
      // Subscribe trước khi emit (broadcast stream không replay — nếu emit trước
      // khi read thì authStateProvider chưa có value).
      container.listen(authStateProvider, (_, _) {});
      repo.emitUid('u1');

      await ctrl().enableReminders();

      expect(container.read(remindersEnabledProvider), isTrue);
      expect(scheduler.requestPermissionCalled, isTrue);
      expect(coordinator.rescheduleCalls, 1);
      expect(coordinator.reschedules.single.uid, 'u1');
      expect(coordinator.reschedules.single.remindersEnabled, isTrue);
    });

    test('enableReminders: có quyền từ đầu → enabled và reschedule', () async {
      scheduler.permission = true;
      container.listen(authStateProvider, (_, _) {});
      repo.emitUid('u1');

      final outcome = await ctrl().enableReminders();

      expect(outcome, ReminderEnableOutcome.enabled);
      expect(container.read(remindersEnabledProvider), isTrue);
      expect(coordinator.rescheduleCalls, 1);
    });

    test('enableReminders: từ chối quyền → permissionDenied, pref vẫn true, không reschedule', () async {
      scheduler
        ..permission = false
        ..grantOnRequest = false;
      container.listen(authStateProvider, (_, _) {});
      repo.emitUid('u1');

      final outcome = await ctrl().enableReminders();

      expect(outcome, ReminderEnableOutcome.permissionDenied);
      expect(container.read(remindersEnabledProvider), isTrue);
      expect(scheduler.requestPermissionCalled, isTrue);
      expect(coordinator.rescheduleCalls, 0);
    });

    test('disableReminders: pref=false và hủy lịch ngay', () async {
      await ctrl().disableReminders();

      expect(container.read(remindersEnabledProvider), isFalse);
      expect(coordinator.cancelAllCalls, 1);
    });
  });
}
