import 'dart:async';

import 'package:vocaboost_app/features/gamification/domain/reminder_coordinator.dart';
import 'package:vocaboost_app/features/gamification/domain/reminder_planner.dart';
import 'package:vocaboost_app/features/gamification/domain/reminder_scheduler.dart';
import 'package:vocaboost_app/features/gamification/presentation/providers/reminder_providers.dart';

export 'package:vocaboost_app/features/gamification/presentation/providers/reminder_providers.dart';

/// Fake [ReminderScheduler] cho test (P10-5). Ghi nhận lời gọi; có thể cấu
/// hình quyền/lỗi.
class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.permission = true, this.grantOnRequest = false});

  bool permission;
  bool grantOnRequest;
  bool requestPermissionCalled = false;
  int hasPermissionCalls = 0;
  int cancelAllCalls = 0;
  final List<PlannedReminder> scheduled = [];
  int showTestInCalls = 0;
  Duration? lastTestDelay;
  Object? scheduleErrorToThrow;
  Object? cancelAllErrorToThrow;
  final List<String> callLog = [];

  /// Khi khác null, `requestPermission` chờ [permissionGate] rồi mới trả.
  /// Dùng để test chống bấm đúp trong lúc hộp thoại quyền đang mở.
  Completer<void>? permissionGate;

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalled = true;
    callLog.add('requestPermission');
    final gate = permissionGate;
    if (gate != null) await gate.future;
    if (grantOnRequest) permission = true;
    return permission;
  }

  @override
  Future<bool> hasPermission() async {
    hasPermissionCalls++;
    return permission;
  }

  @override
  Future<void> schedule(List<PlannedReminder> reminders) async {
    final e = scheduleErrorToThrow;
    if (e != null) throw e;
    callLog.add('schedule');
    scheduled.addAll(reminders);
  }

  @override
  Future<void> cancelAll() async {
    final e = cancelAllErrorToThrow;
    if (e != null) throw e;
    cancelAllCalls++;
    callLog.add('cancelAll');
  }

  @override
  Future<void> showTestIn(Duration delay) async {
    showTestInCalls++;
    lastTestDelay = delay;
    callLog.add('showTestIn');
  }
}

/// Fake [ReminderCoordinator] cho test (P10-5).
class FakeReminderCoordinator implements ReminderCoordinator {
  int rescheduleCalls = 0;
  final List<({String uid, bool remindersEnabled})> reschedules = [];
  int cancelAllCalls = 0;
  int showTestInCalls = 0;
  Duration? lastTestDelay;
  ReminderTestOutcome showTestInOutcome = ReminderTestOutcome.scheduled;

  @override
  Future<void> reschedule({required String uid, required bool remindersEnabled}) async {
    rescheduleCalls++;
    reschedules.add((uid: uid, remindersEnabled: remindersEnabled));
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
  }

  @override
  Future<ReminderTestOutcome> showTestIn(Duration delay) async {
    showTestInCalls++;
    lastTestDelay = delay;
    return showTestInOutcome;
  }
}

/// Notifier hằng số cho test (không đọc SharedPreferences).
class ConstRemindersEnabled extends RemindersEnabledNotifier {
  ConstRemindersEnabled(this.value);

  final bool value;

  @override
  bool build() => value;
}

class ConstReminderPermissionAsked extends ReminderPermissionAskedNotifier {
  ConstReminderPermissionAsked(this.value);

  final bool value;

  @override
  bool build() => value;
}
