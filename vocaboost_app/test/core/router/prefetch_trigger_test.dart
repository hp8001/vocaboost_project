import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/main.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_reminder.dart';
import '../../helpers/fake_vocabulary_repositories.dart';

UserProfile _profile({bool isDisabled = false}) {
  final now = DateTime.now().toUtc();
  return UserProfile(
    uid: 'u1',
    displayName: 'Minh',
    email: 'minh@example.com',
    role: 'learner',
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
  FakeAuthRepository repo, {
  required FakeTopicRepository fakeTopics,
  required FakeVocabularyRepository fakeVocab,
}) async {
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authRepositoryProvider.overrideWithValue(repo),
      reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
      reminderCoordinatorProvider.overrideWithValue(FakeReminderCoordinator()),
      remindersEnabledProvider.overrideWith(() => ConstRemindersEnabled(true)),
      reminderPermissionAskedProvider.overrideWith(() => ConstReminderPermissionAsked(true)),
      topicRepositoryProvider.overrideWithValue(fakeTopics),
      vocabularyRepositoryProvider.overrideWithValue(fakeVocab),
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

  group('main.dart — kích hoạt prefetch', () {
    testWidgets('hồ sơ learner hợp lệ → prefetch đúng một lần', (tester) async {
      final repo = FakeAuthRepository();
      final fakeTopics = FakeTopicRepository();
      final fakeVocab = FakeVocabularyRepository();
      await _pumpApp(
        tester,
        prefs,
        repo,
        fakeTopics: fakeTopics,
        fakeVocab: fakeVocab,
      );

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();

      expect(fakeTopics.prefetchActiveTopicsCalls, 1);
      expect(fakeVocab.prefetchActiveVocabulariesCalls, 1);
    });

    testWidgets('cache tạm (fromCache=true) rồi server → prefetch đúng một lần',
        (tester) async {
      final repo = FakeAuthRepository();
      final fakeTopics = FakeTopicRepository();
      final fakeVocab = FakeVocabularyRepository();
      await _pumpApp(
        tester,
        prefs,
        repo,
        fakeTopics: fakeTopics,
        fakeVocab: fakeVocab,
      );

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(), fromCache: true);
      await tester.pumpAndSettle();
      expect(fakeTopics.prefetchActiveTopicsCalls, 1);

      repo.emitProfile(_profile());
      await tester.pumpAndSettle();
      expect(fakeTopics.prefetchActiveTopicsCalls, 1);
      expect(fakeVocab.prefetchActiveVocabulariesCalls, 1);
    });

    testWidgets('hồ sơ isDisabled → 0 lần gọi', (tester) async {
      final repo = FakeAuthRepository();
      final fakeTopics = FakeTopicRepository();
      final fakeVocab = FakeVocabularyRepository();
      await _pumpApp(
        tester,
        prefs,
        repo,
        fakeTopics: fakeTopics,
        fakeVocab: fakeVocab,
      );

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile(isDisabled: true));
      await tester.pumpAndSettle();

      expect(fakeTopics.prefetchActiveTopicsCalls, 0);
      expect(fakeVocab.prefetchActiveVocabulariesCalls, 0);
    });
  });
}
