import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/constants/reminder_constants.dart';
import '../domain/reminder_planner.dart';
import '../domain/reminder_scheduler.dart';

/// Hiện thực [ReminderScheduler] trên `FlutterLocalNotificationsPlugin` (23.x).
///
/// - Khởi tạo plugin lazy (lần gọi đầu tiên); icon mặc định = icon app
///   (`@mipmap/ic_launcher`), timezone local = UTC → mốc lịch là tuyệt đối
///   UTC (không cần flutter_timezone).
/// - Lịch KHÔNG chính xác tuyệt đối: `AndroidScheduleMode.inexactAllowWhileIdle`
///   (không xin quyền báo thức chính xác).
/// - Mọi lỗi platform bị nuốt + log debug (best-effort, không ném ra).
class LocalNotificationsReminderScheduler implements ReminderScheduler {
  LocalNotificationsReminderScheduler({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _initFuture;

  Future<void> _ensureInitialized() => _initFuture ??= _initialize();

  Future<void> _initialize() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('UTC'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      // Bấm thông báo chỉ mở app — không điều hướng riêng, không payload.
      onDidReceiveNotificationResponse: (_) {},
    );
  }

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      ReminderConstants.notificationChannelId,
      ReminderConstants.notificationChannelName,
      channelDescription: 'Nhắc học từ vựng và giữ chuỗi học.',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<bool> requestPermission() async {
    try {
      await _ensureInitialized();
      final android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
      return false;
    } catch (e) {
      _log(e);
      return false;
    }
  }

  @override
  Future<bool> hasPermission() async {
    try {
      await _ensureInitialized();
      final android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.areNotificationsEnabled() ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        final options = await ios.checkPermissions();
        return options?.isEnabled ?? false;
      }
      return false;
    } catch (e) {
      _log(e);
      return false;
    }
  }

  @override
  Future<void> schedule(List<PlannedReminder> reminders) async {
    try {
      await _ensureInitialized();
      for (final r in reminders) {
        await _plugin.zonedSchedule(
          id: r.id,
          title: r.title,
          body: r.body,
          scheduledDate: tz.TZDateTime.from(r.scheduledAt, tz.local),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      _log(e);
    }
  }

  @override
  Future<void> cancelAll() async {
    try {
      await _ensureInitialized();
      for (var id = ReminderConstants.dueReminderBaseId;
          id <
              ReminderConstants.dueReminderBaseId +
                  ReminderConstants.reminderHorizonDays;
          id++) {
        await _plugin.cancel(id: id);
      }
      await _plugin.cancel(id: ReminderConstants.streakReminderId);
    } catch (e) {
      _log(e);
    }
  }

  @override
  Future<void> showTestIn(Duration delay) async {
    try {
      await _ensureInitialized();
      await _plugin.zonedSchedule(
        id: ReminderConstants.testReminderId,
        title: 'VocaBoost',
        body: 'Đây là thông báo thử.',
        scheduledDate: tz.TZDateTime.now(tz.local).add(delay),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      _log(e);
    }
  }

  void _log(Object e) {
    if (kDebugMode) debugPrint('[LocalNotificationsReminderScheduler] $e');
  }
}
