/// Cấu hình nhắc học (P10-4): giờ phát, chân trời, id ổn định.
///
/// Nguồn sự thật: docs/master_plan_v33.json > project_plan tuần 9
/// (flutter_local_notifications: nhắc 20:00 giữ streak) + mở rộng user:
/// thêm nhắc "từ đến hạn" 08:00 trong reminderHorizonDays ngày.
abstract final class ReminderConstants {
  ReminderConstants._();

  /// Giờ (theo ngày lịch UTC+7) phát nhắc "từ đến hạn".
  static const int dueReminderHour = 8;

  /// Giờ phát nhắc giữ streak (plan tuần 9: 20:00).
  static const int streakReminderHour = 20;

  /// Số ngày VN nhìn về trước để lập lịch nhắc từ đến hạn
  /// (offset 0..horizon-1; quá chân trời → không đặt).
  static const int reminderHorizonDays = 7;

  /// Id gốc của nhắc từ đến hạn: id = base + offset ngày VN (0..horizon-1).
  /// Ổn định, dùng để hủy sau này (P10-5).
  static const int dueReminderBaseId = 1000;

  /// Id cố định của nhắc giữ streak (tối đa 1 cái).
  static const int streakReminderId = 9000;
}
