import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/widgets/app_bottom_nav.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/gamification/data/firestore_today_learned_reader.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/home_goal_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/home_screen.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/features/statistics/presentation/providers/stats_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import 'fake_progress_repository.dart';
import 'fake_reminder.dart';
import 'fake_study_session_reader.dart';
import 'fake_study_session_sink.dart';
import 'fake_today_learned_reader.dart';
import 'fake_tts_service.dart';
import 'fake_vocabulary_repositories.dart';

final DateTime defaultHomeNow = DateTime.utc(2026, 11, 20, 8, 0);

/// Hồ sơ mặc định cho test Home: streak 7 (lastStudyDate hôm qua), totalXP 380 → Cấp 3.
UserProfile makeHomeProfile({
  String uid = 'u1',
  String displayName = 'Minh',
  String? photoUrl,
  int totalXP = 380,
  int currentStreak = 7,
  DateTime? lastStudyDate,
  bool neverStudied = false,
  int level = 3,
}) {
  final now = DateTime.now().toUtc();
  return UserProfile(
    uid: uid,
    displayName: displayName,
    email: 'minh@example.com',
    photoUrl: photoUrl,
    role: 'learner',
    level: level,
    totalXP: totalXP,
    currentStreak: currentStreak,
    longestStreak: 10,
    lastStudyDate: neverStudied
        ? null
        : (lastStudyDate ?? DateTime.utc(2026, 11, 19, 8, 0)),
    weeklyXP: 0,
    weeklyXPResetAt: DateTime.utc(2026, 11, 23, 17, 0),
    totalWordsLearned: 50,
    dailyGoal: 10,
    isDisabled: false,
    createdAt: now.subtract(const Duration(days: 30)),
  );
}

Widget _markerScaffold(String text) =>
    Scaffold(body: Center(child: Text(text)));

/// Router tiêu chuẩn cho test Home: gồm đủ các route đích mà Home điều hướng tới.
GoRouter homeRouter() => GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(path: '/topics', builder: (_, _) => _markerScaffold('TOPICS')),
        GoRoute(path: '/review', builder: (_, _) => _markerScaffold('REVIEW')),
        GoRoute(path: '/learn/:topicId', builder: (_, _) => _markerScaffold('LEARN')),
        GoRoute(path: '/quiz/mc', builder: (_, _) => _markerScaffold('QUIZ')),
        GoRoute(path: '/quiz/fill', builder: (_, _) => _markerScaffold('FILL')),
        GoRoute(path: '/quiz/listen', builder: (_, _) => _markerScaffold('LISTEN')),
        GoRoute(path: '/pronunciation', builder: (_, _) => _markerScaffold('PRONUNCIATION')),
        GoRoute(path: '/leaderboard', builder: (_, _) => _markerScaffold('LEADERBOARD')),
        GoRoute(path: '/badges', builder: (_, _) => _markerScaffold('BADGES')),
        GoRoute(path: '/profile', builder: (_, _) => _markerScaffold('PROFILE')),
      ],
    );

/// Pump HomeScreen với đầy đủ override (profile, topics, vocab, progress, sink, now).
Future<void> pumpHome(
  WidgetTester tester, {
  GoRouter? router,
  UserProfile? profile,
  FakeTopicRepository? topics,
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  DateTime Function()? now,
  TodayLearnedReader? todayLearned,
  DateTime? firstSessionDate,
  bool hideProfile = false,
  FakeReminderScheduler? reminderScheduler,
  FakeReminderCoordinator? reminderCoordinator,
  bool remindersEnabled = true,
  bool reminderPermissionAsked = true,
}) async {
  final r = router ?? homeRouter();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(hideProfile ? null : (profile ?? makeHomeProfile())),
        ),
        topicRepositoryProvider.overrideWithValue(topics ?? FakeTopicRepository()),
        vocabularyRepositoryProvider.overrideWithValue(vocab ?? FakeVocabularyRepository()),
        progressRepositoryProvider.overrideWithValue(progress ?? FakeProgressRepository()),
        studySessionSinkProvider.overrideWithValue(FakeStudySessionSink()),
        nowProvider.overrideWithValue(now ?? () => defaultHomeNow),
        ttsServiceProvider.overrideWithValue(FakeTtsService()),
        todayLearnedReaderProvider.overrideWithValue(
          todayLearned ?? FakeTodayLearnedReader(),
        ),
        studySessionReaderProvider.overrideWithValue(
          FakeStudySessionReader(firstSessionDate: firstSessionDate),
        ),
        reminderSchedulerProvider.overrideWithValue(reminderScheduler ?? FakeReminderScheduler()),
        reminderCoordinatorProvider.overrideWithValue(reminderCoordinator ?? FakeReminderCoordinator()),
        remindersEnabledProvider.overrideWith(() => ConstRemindersEnabled(remindersEnabled)),
        reminderPermissionAskedProvider.overrideWith(() => ConstReminderPermissionAsked(reminderPermissionAsked)),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Find trong khu "Luyện tập" (khu tạm hiện ở mọi trạng thái).
Finder inTempTools(String label) => find.descendant(
      of: find.byKey(const Key('tempToolsSection')),
      matching: find.text(label),
    );

/// Find tab trên thanh điều hướng đáy (AppBottomNav).
Finder navTab(String label) => find.descendant(
      of: find.byType(AppBottomNav),
      matching: find.text(label),
    );
