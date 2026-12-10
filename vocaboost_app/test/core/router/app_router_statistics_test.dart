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

UserProfile _profile({String uid = 'u1', String role = 'learner'}) {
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
    isDisabled: false,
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
  await tester.pump();
  return container;
}

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  group('route /stats', () {
    testWidgets('learner truy cập /stats được phép', (tester) async {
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

      router.go('/stats');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(router.state.matchedLocation, '/stats');
    });

    testWidgets('admin mở /stats bị đưa về /admin', (tester) async {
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

      router.go('/stats');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');
    });
  });
}
