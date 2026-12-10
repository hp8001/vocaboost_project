import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/gamification/presentation/widgets/reminder_permission_gate.dart';

import '../../../helpers/fake_reminder.dart';

Future<ProviderContainer> _pumpGate(
  WidgetTester tester, {
  required bool asked,
  required FakeReminderScheduler scheduler,
  FakeReminderCoordinator? coordinator,
}) async {
  SharedPreferences.setMockInitialValues({'reminderPermissionAsked': asked});
  final prefs = await SharedPreferences.getInstance();
  final authCtrl = StreamController<String?>.broadcast(sync: true);
  addTearDown(authCtrl.close);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authStateProvider.overrideWith((ref) => authCtrl.stream),
      reminderSchedulerProvider.overrideWithValue(scheduler),
      reminderCoordinatorProvider.overrideWithValue(coordinator ?? FakeReminderCoordinator()),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(body: const ReminderPermissionGate()),
      ),
    ),
  );
  // Gắn listener TRƯỚC khi phát uid (broadcast không giữ giá trị cũ; emit trước
  // khi có listener sẽ bị rơi). Dùng listen (giữ subscription) thay vì read.
  final authSub = container.listen(authStateProvider, (_, _) {});
  addTearDown(authSub.close);
  authCtrl.add('u1');
  await tester.pump();
  await tester.pumpAndSettle(); // để dialog (nếu có) hiển thị hẳn
  return container;
}

void main() {
  group('ReminderPermissionGate — xin quyền lần đầu', () {
    testWidgets('cờ chưa đặt + chưa quyền → hiện dialog; "Để sau" không xin quyền hệ thống, cờ asked=true',
        (tester) async {
      final scheduler = FakeReminderScheduler(permission: false);
      final coordinator = FakeReminderCoordinator();
      final container = await _pumpGate(tester, asked: false, scheduler: scheduler, coordinator: coordinator);

      expect(find.text('Cho phép VocaBoost nhắc bạn ôn từ và giữ chuỗi học?'), findsOneWidget);

      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();

      expect(scheduler.requestPermissionCalled, isFalse);
      expect(coordinator.rescheduleCalls, 0);
      expect(container.read(reminderPermissionAskedProvider), isTrue);
    });

    testWidgets('"Cho phép" → xin quyền hệ thống; được cấp → reschedule(uid, enabled:true)',
        (tester) async {
      final scheduler = FakeReminderScheduler(permission: false, grantOnRequest: true);
      final coordinator = FakeReminderCoordinator();
      final container = await _pumpGate(tester, asked: false, scheduler: scheduler, coordinator: coordinator);

      await tester.tap(find.text('Cho phép'));
      await tester.pumpAndSettle();

      expect(scheduler.requestPermissionCalled, isTrue);
      await tester.runAsync(() async {
        for (var i = 0; i < 100 && coordinator.rescheduleCalls == 0; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      });
      expect(coordinator.rescheduleCalls, 1);
      expect(coordinator.reschedules.single.uid, 'u1');
      expect(coordinator.reschedules.single.remindersEnabled, isTrue);
      expect(container.read(reminderPermissionAskedProvider), isTrue);
    });

    testWidgets('đã có quyền (Android <13/cài lại) → KHÔNG hiện dialog, đặt cờ + reschedule luôn',
        (tester) async {
      final scheduler = FakeReminderScheduler(permission: true);
      final coordinator = FakeReminderCoordinator();
      final container = await _pumpGate(tester, asked: false, scheduler: scheduler, coordinator: coordinator);

      expect(find.text('Cho phép VocaBoost nhắc bạn ôn từ và giữ chuỗi học?'), findsNothing);
      expect(scheduler.requestPermissionCalled, isFalse);
      await tester.runAsync(() async {
        for (var i = 0; i < 100 && coordinator.rescheduleCalls == 0; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      });
      expect(coordinator.rescheduleCalls, 1);
      expect(container.read(reminderPermissionAskedProvider), isTrue);
    });

    testWidgets('cờ đã đặt → không hiện dialog, không làm gì', (tester) async {
      final scheduler = FakeReminderScheduler(permission: false);
      final coordinator = FakeReminderCoordinator();
      await _pumpGate(tester, asked: true, scheduler: scheduler, coordinator: coordinator);

      expect(find.text('Cho phép VocaBoost nhắc bạn ôn từ và giữ chuỗi học?'), findsNothing);
      expect(scheduler.requestPermissionCalled, isFalse);
      expect(coordinator.rescheduleCalls, 0);
    });
  });
}
