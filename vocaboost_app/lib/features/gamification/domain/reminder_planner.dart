import '../../../core/constants/reminder_constants.dart';
import '../../../core/utils/date_utils.dart';
import '../../learning/domain/word_progress.dart';
import '../../vocabulary/domain/topic.dart';
import '../../vocabulary/domain/vocabulary.dart';

/// Loại nhắc học: từ đến hạn (`due`) hoặc giữ streak (`streak`).
enum ReminderKind { due, streak }

/// Một nhắc đã lập lịch (bất biến). `scheduledAt` luôn được chuẩn hóa về UTC.
class PlannedReminder {
  PlannedReminder({
    required this.id,
    required this.kind,
    required DateTime scheduledAt,
    required this.title,
    required this.body,
  }) : scheduledAt = scheduledAt.toUtc();

  /// Id ổn định, dùng để hủy nhắc sau này (P10-5).
  final int id;
  final ReminderKind kind;

  /// Thời điểm phát (UTC), luôn > now tại lúc lập lịch.
  final DateTime scheduledAt;
  final String title;
  final String body;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlannedReminder &&
          id == other.id &&
          kind == other.kind &&
          scheduledAt == other.scheduledAt &&
          title == other.title &&
          body == other.body;

  @override
  int get hashCode => Object.hash(id, kind, scheduledAt, title, body);

  @override
  String toString() => 'PlannedReminder(id: $id, kind: $kind, '
      'scheduledAt: $scheduledAt, title: $title)';
}

/// Lập lịch nhắc học (logic thuần, không Firebase/Flutter).
///
/// Mọi giờ tính theo ngày lịch UTC+7: giờ phát =
/// `startOfVietnamDayUtc(now) + Duration(days: offset, hours: giờ)` (UTC).
/// `now` và mọi DateTime đầu vào được chuẩn hóa về UTC trước khi tính.
class ReminderPlanner {
  const ReminderPlanner();

  /// Gộp nhắc từ đến hạn + nhắc giữ streak, sắp theo `scheduledAt` tăng dần
  /// (hòa thì theo `id`).
  List<PlannedReminder> planReminders({
    required DateTime now,
    required List<DateTime> dueDates,
    int currentStreak = 0,
    DateTime? lastStudyDate,
  }) {
    final result = <PlannedReminder>[
      ...planDueReminders(now: now, dueDates: dueDates),
    ];
    final streak = planStreakReminder(
      now: now,
      currentStreak: currentStreak,
      lastStudyDate: lastStudyDate,
    );
    if (streak != null) result.add(streak);
    result.sort((a, b) {
      final byTime = a.scheduledAt.compareTo(b.scheduledAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    return List.unmodifiable(result);
  }

  /// Nhắc "từ đến hạn": với mỗi ngày VN offset 0..(horizon-1),
  /// count = số nextReviewDate < đầu ngày kế tiếp (từ quá hạn dồn vào
  /// mọi ngày). Nếu count > 0 và giờ phát (08:00) > now → thêm 1 nhắc.
  List<PlannedReminder> planDueReminders({
    required DateTime now,
    required List<DateTime> dueDates,
  }) {
    final nowUtc = now.toUtc();
    final todayStart = startOfVietnamDayUtc(nowUtc);
    final normalizedDue = [for (final d in dueDates) d.toUtc()];

    final result = <PlannedReminder>[];
    int? lastAnnouncedCount;
    for (var offset = 0;
        offset < ReminderConstants.reminderHorizonDays;
        offset++) {
      final dayStart = todayStart.add(Duration(days: offset));
      var count = 0;
      for (final d in normalizedDue) {
        if (d.isBefore(dayStart.add(const Duration(days: 1)))) count++;
      }
      if (count == 0) continue;
      // Chỉ thêm nhắc khi count dồn tích TĂNG so với nhắc đã thông báo
      // (tránh spam cùng một nội dung mỗi ngày; ngày đã qua giờ phát
      // không được tính là "đã thông báo").
      if (lastAnnouncedCount != null && count <= lastAnnouncedCount) {
        continue;
      }
      final fireAt = dayStart.add(
        Duration(hours: ReminderConstants.dueReminderHour),
      );
      if (!fireAt.isAfter(nowUtc)) continue;
      lastAnnouncedCount = count;
      result.add(
        PlannedReminder(
          id: ReminderConstants.dueReminderBaseId + offset,
          kind: ReminderKind.due,
          scheduledAt: fireAt,
          title: 'VocaBoost',
          body: 'Hôm nay có $count từ cần ôn. Ôn ngay để không quên nhé!',
        ),
      );
    }
    return List.unmodifiable(result);
  }

  /// Nhắc giữ streak (tối đa 1): chỉ khi currentStreak > 0, lastStudyDate
  /// không null và streak còn hiệu lực (cách hôm nay ≤ 1 ngày VN).
  /// - Đã học hôm nay (cách 0 ngày) → 20:00 ngày mai.
  /// - Chưa học hôm nay (cách đúng 1 ngày) → 20:00 hôm nay nếu giờ đó > now.
  /// - lastStudyDate ở tương lai → coi như đã học hôm nay (khớp StreakManager).
  PlannedReminder? planStreakReminder({
    required DateTime now,
    required int currentStreak,
    DateTime? lastStudyDate,
  }) {
    if (currentStreak <= 0 || lastStudyDate == null) return null;
    final nowUtc = now.toUtc();
    final diff = vietnamDayDifference(nowUtc, lastStudyDate.toUtc());
    if (diff > 1) return null;

    final todayStart = startOfVietnamDayUtc(nowUtc);
    final fireAt = diff <= 0
        ? todayStart
            .add(const Duration(days: 1))
            .add(Duration(hours: ReminderConstants.streakReminderHour))
        : todayStart.add(Duration(hours: ReminderConstants.streakReminderHour));
    if (diff == 1 && !fireAt.isAfter(nowUtc)) return null;

    return PlannedReminder(
      id: ReminderConstants.streakReminderId,
      kind: ReminderKind.streak,
      scheduledAt: fireAt,
      title: 'VocaBoost',
      body: diff <= 0
          ? 'Mai nhớ học để giữ chuỗi $currentStreak ngày nhé!'
          : 'Giữ chuỗi $currentStreak ngày của bạn nhé! Hôm nay bạn chưa học.',
    );
  }
}

/// Trả về `nextReviewDate` của các WordProgress thuộc từ active VÀ chủ đề
/// active (cùng quy tắc `computeStudyTargetProgress`); tiến độ mồ côi bỏ qua.
List<DateTime> dueDatesOfActiveWords({
  required List<WordProgress> progress,
  required List<Vocabulary> activeVocabs,
  required List<Topic> activeTopics,
}) {
  final activeTopicIds = {for (final t in activeTopics) t.id};
  final activeWordIds = {
    for (final v in activeVocabs)
      if (v.isActive && activeTopicIds.contains(v.topicId)) v.id,
  };
  return [
    for (final p in progress)
      if (activeWordIds.contains(p.wordId)) p.nextReviewDate,
  ];
}
