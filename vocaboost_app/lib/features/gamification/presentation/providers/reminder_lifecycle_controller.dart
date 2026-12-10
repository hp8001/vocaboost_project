import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../profile/domain/user_profile.dart';
import '../../domain/reminder_coordinator.dart';
import 'reminder_providers.dart';

/// Cầu nối giữa vòng đời app (listener trong main.dart / Home) và coordinator.
class ReminderLifecycleController {
  ReminderLifecycleController(this._ref);

  final Ref _ref;

  String? _profileRescheduledUid;

  /// Reschedule từ hồ sơ CHỈ chạy MỘT lần cho mỗi uid trong mỗi lần mở app
  /// (không chạy lại khi hồ sơ phát lại). Các lần sau do decorator sau phiên.
  Future<void> onProfileChanged(UserProfile? profile) async {
    if (profile == null || profile.isDisabled) return;
    if (_profileRescheduledUid == profile.uid) return;
    _profileRescheduledUid = profile.uid;
    final enabled = _ref.read(remindersEnabledProvider);
    await _ref.read(reminderCoordinatorProvider).reschedule(
          uid: profile.uid,
          remindersEnabled: enabled,
        );
  }

  /// Đăng xuất (uid → null): hủy toàn bộ lịch nhắc.
  Future<void> onAuthChanged(String? uid) async {
    if (uid == null) {
      await _ref.read(reminderCoordinatorProvider).cancelAll();
    }
  }

  /// Dành cho P11 (công tắc bật): đặt pref true, xin quyền nếu chưa có, rồi
  /// reschedule.
  Future<void> enableReminders() async {
    await _ref.read(remindersEnabledProvider.notifier).setEnabled(true);
    final scheduler = _ref.read(reminderSchedulerProvider);
    if (!await scheduler.hasPermission()) {
      await scheduler.requestPermission();
    }
    final uid = _ref.read(authStateProvider).value;
    if (uid != null) {
      await _ref.read(reminderCoordinatorProvider).reschedule(
            uid: uid,
            remindersEnabled: true,
          );
    }
  }

  Future<ReminderTestOutcome> showTestIn(Duration delay) =>
      _ref.read(reminderCoordinatorProvider).showTestIn(delay);
}

/// Cầu nối vòng đời app ↔ coordinator (dùng trong main.dart và Home).
final reminderLifecycleControllerProvider = Provider<ReminderLifecycleController>(
  (ref) => ReminderLifecycleController(ref),
);
