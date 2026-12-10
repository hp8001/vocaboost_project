import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../providers/reminder_providers.dart';
import 'reminder_permission_dialog.dart';

/// Widget rỗng đặt trong Home: lần đầu vào Home sau đăng nhập (cờ
/// `reminderPermissionAsked` chưa đặt) sẽ tự hỏi xin quyền.
///
/// - Nếu đã có quyền rồi (Android < 13 hoặc cài lại) → KHÔNG hiện hộp thoại,
///   chỉ đặt cờ và reschedule luôn.
/// - 'Để sau' → đặt cờ (không hỏi lại), không xin quyền.
/// - 'Cho phép' → xin quyền hệ thống; được cấp thì reschedule.
/// - Mọi lỗi bị nuốt (best-effort), không bao giờ làm sập app.
class ReminderPermissionGate extends ConsumerStatefulWidget {
  const ReminderPermissionGate({super.key});

  @override
  ConsumerState<ReminderPermissionGate> createState() =>
      _ReminderPermissionGateState();
}

class _ReminderPermissionGateState extends ConsumerState<ReminderPermissionGate> {
  bool _attempted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAsk());
  }

  Future<void> _maybeAsk() async {
    if (_attempted) return;
    _attempted = true;
    try {
      if (ref.read(reminderPermissionAskedProvider)) return;

      final scheduler = ref.read(reminderSchedulerProvider);
      if (await scheduler.hasPermission()) {
        await ref.read(reminderPermissionAskedProvider.notifier).markAsked();
        await _rescheduleIfSignedIn();
        return;
      }

      await ref.read(reminderPermissionAskedProvider.notifier).markAsked();
      if (!mounted) return;
      final granted = await showReminderPermissionDialog(context);
      if (!granted) return;

      final grantedBySystem = await scheduler.requestPermission();
      if (!grantedBySystem && !await scheduler.hasPermission()) return;
      await _rescheduleIfSignedIn();
    } catch (_) {
      // Best-effort: không bao giờ làm sập app.
    }
  }

  Future<void> _rescheduleIfSignedIn() async {
    final uid = await _currentUid();
    if (uid == null) return;
    await ref.read(reminderCoordinatorProvider).reschedule(
          uid: uid,
          remindersEnabled: true,
        );
  }

  /// Đọc uid hiện tại. Trong thực tế Home chỉ hiện sau khi đã đăng nhập nên
  /// giá trị đã có sẵn; nếu chưa, chờ tối đa ~500ms (lớp phòng hộ).
  Future<String?> _currentUid() async {
    for (var i = 0; i < 50; i++) {
      final uid = ref.read(authStateProvider).value;
      if (uid != null) return uid;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
