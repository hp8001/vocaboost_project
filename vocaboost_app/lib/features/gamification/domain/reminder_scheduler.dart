import 'reminder_planner.dart';

/// Giao diện lập lịch nhắc học (bọc plugin) — thuần Dart, không import
/// Flutter/Firebase nên thay được bằng fake trong unit test.
abstract class ReminderScheduler {
  /// Xin quyền hiển thị thông báo (hệ thống). Trả true nếu được cấp.
  Future<bool> requestPermission();

  /// Kiểm tra đã có quyền hiển thị thông báo chưa.
  Future<bool> hasPermission();

  /// Lập lịch [reminders] (mỗi nhắc có id ổn định, scheduledAt UTC).
  Future<void> schedule(List<PlannedReminder> reminders);

  /// Hủy ĐÚNG các id nhắc học thuộc ReminderConstants (due + streak);
  /// không hủy thông báo khác, không hủy id thử.
  Future<void> cancelAll();

  /// Hiện thông báo thử sau [delay] (id riêng ReminderConstants.testReminderId).
  Future<void> showTestIn(Duration delay);
}
