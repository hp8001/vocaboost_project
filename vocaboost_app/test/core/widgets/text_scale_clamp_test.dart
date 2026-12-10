import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/router/app_router.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/widgets/app_bottom_nav.dart';
import 'package:vocaboost_app/core/widgets/text_scale_clamp.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/topic_list_screen.dart';
import 'package:vocaboost_app/main.dart';

import '../../helpers/fake_auth_repository.dart';
import '../../helpers/fake_reminder.dart';
import '../../helpers/fake_progress_repository.dart';
import '../../helpers/fake_vocabulary_repositories.dart';

class _Probe extends StatelessWidget {
  const _Probe({required this.onValue});

  final ValueChanged<double> onValue;

  @override
  Widget build(BuildContext context) {
    onValue(MediaQuery.textScalerOf(context).scale(10));
    return const SizedBox.shrink();
  }
}

void _setLargeTextAndSmallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

UserProfile _profile({String uid = 'u1'}) {
  final now = DateTime.now().toUtc();
  return UserProfile(
    uid: uid,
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
    isDisabled: false,
    createdAt: now,
  );
}

void main() {
  group('TextScaleClamp', () {
    testWidgets('clamp tối đa 1.3; giữ nguyên khi dưới ngưỡng', (tester) async {
      double? value;

      Future<void> pump(double scale) async {
        value = null;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          MaterialApp(
            home: TextScaleClamp(child: _Probe(onValue: (v) => value = v)),
          ),
        );
      }

      await pump(2.0);
      expect(value, closeTo(13, 0.001));

      await pump(1.0);
      expect(value, closeTo(10, 0.001));

      await pump(0.85);
      expect(value, closeTo(8.5, 0.001));
    });
  });

  group('Không overflow ở textScale 2.0 khi bọc TextScaleClamp', () {
    testWidgets('TopicListScreen: không overflow ở 360×640, textScale 2.0', (tester) async {
      _setLargeTextAndSmallScreen(tester);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => Stream.value('u1')),
            topicRepositoryProvider.overrideWithValue(
              FakeTopicRepository(
                topics: [
                  makeTopic(totalWords: 10, nameVi: 'Đồ ăn & thức uống'),
                ],
              ),
            ),
            vocabularyRepositoryProvider.overrideWithValue(
              FakeVocabularyRepository(
                vocabularies: [
                  for (var i = 1; i <= 10; i++)
                    makeVocabulary(id: 'w$i', word: 'word$i'),
                ],
              ),
            ),
            progressRepositoryProvider.overrideWithValue(FakeProgressRepository()),
            nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 20, 8, 0)),
          ],
          child: const MaterialApp(
            home: TextScaleClamp(child: TopicListScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('AppBottomNav: không overflow ở 360×640, textScale 2.0', (tester) async {
      _setLargeTextAndSmallScreen(tester);

      const items = [
        AppBottomNavItem(
          label: 'Trang chủ',
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
        ),
        AppBottomNavItem(
          label: 'Chủ đề',
          icon: Icons.grid_view_outlined,
          selectedIcon: Icons.grid_view,
        ),
        AppBottomNavItem(label: 'Ôn tập', icon: Icons.autorenew),
        AppBottomNavItem(
          label: 'Xếp hạng',
          icon: Icons.emoji_events_outlined,
          selectedIcon: Icons.emoji_events,
        ),
        AppBottomNavItem(
          label: 'Hồ sơ',
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const Expanded(child: SizedBox.shrink()),
                TextScaleClamp(
                  child: AppBottomNav(
                    items: items,
                    currentIndex: 1,
                    onDestinationSelected: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('VocaBoostApp — builder gắn TextScaleClamp có hiệu lực', () {
    testWidgets('textScale 2.0 bị clamp; không overflow khi mở /topics', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = FakeAuthRepository();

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

      _setLargeTextAndSmallScreen(tester);

      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const VocaBoostApp()),
      );
      await tester.pump();

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(_profile());
      await tester.pumpAndSettle();

      final router = container.read(goRouterProvider);
      expect(router.state.matchedLocation, '/home');

      router.go('/topics');
      await tester.pumpAndSettle();

      expect(find.byType(TextScaleClamp), findsOneWidget);
      final ctx = tester.element(find.byType(Scaffold).first);
      final scaler = MediaQuery.textScalerOf(ctx);
      expect(scaler.scale(10), closeTo(13, 0.001));
      expect(tester.takeException(), isNull);
    });
  });
}
