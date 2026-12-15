import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/router/app_router.dart';
import 'package:vocaboost_app/core/services/ml_kit_language_detection_service.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/features/pronunciation/data/speech_to_text_service.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/main.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_reminder.dart';
import '../../helpers/fake_pronunciation_services.dart';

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
      // Override các service phát âm bằng fake để tránh đụng plugin native khi
      // PronunciationScreen (màn /pronunciation) được mount trong widget test.
      ttsServiceProvider.overrideWithValue(RecordingTtsService(<String>[])),
      speechRecognitionServiceProvider.overrideWithValue(
        GatedSpeechRecognitionService(<String>[]),
      ),
      mlKitLanguageDetectionServiceProvider.overrideWithValue(
        FakeMlKitLanguageDetectionService(),
      ),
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

  group('route /pronunciation', () {
    testWidgets('learner truy cập /pronunciation được phép', (tester) async {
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

      router.go('/pronunciation');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(router.state.matchedLocation, '/pronunciation');
    });

    testWidgets('admin mở /pronunciation bị đưa về /admin', (tester) async {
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

      router.go('/pronunciation');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');
    });
  });

  group('route /pronunciation/word/:wordId', () {
    testWidgets('learner truy cập được phép', (tester) async {
      prefs.setBool('onboarding_seen', true);
      final repo = FakeAuthRepository();
      final container =
          await _pumpApp(tester, prefs, repo, useFakeFirestore: true);
      final router = container.read(goRouterProvider);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();

      router.go('/pronunciation/word/w1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(router.state.matchedLocation, '/pronunciation/word/w1');
    });

    testWidgets('admin mở bị đưa về /admin', (tester) async {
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

      router.go('/pronunciation/word/w1');
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin');
    });
  });

}
