import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/reminder_constants.dart';
import 'package:vocaboost_app/core/utils/date_utils.dart';
import 'package:vocaboost_app/features/gamification/domain/reminder_planner.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

/// Ngày lịch VN dùng làm "hôm nay" trong hầu hết test.
final _todayVn = DateTime.utc(2026, 12, 11);

/// Dựng mốc giờ theo ngày lịch VN [date] tại [hour]:[minute] giờ Việt Nam,
/// trả về DateTime UTC.
DateTime _vn(DateTime date, int hour, [int minute = 0]) =>
    startOfVietnamDayUtc(date).add(Duration(hours: hour, minutes: minute));

WordProgress _progress(String wordId, String topicId, DateTime nextReviewDate) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3,
      difficulty: 5,
      nextReviewDate: nextReviewDate,
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: 1,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

Topic _topic(String id) => Topic(
      id: id,
      nameVi: 'Gia đình',
      nameEn: 'Family',
      icon: '👨‍👩‍👧‍👦',
      totalWords: 2,
      order: 1,
      isActive: true,
    );

Vocabulary _vocab(String id, String topicId, {bool isActive = true}) => Vocabulary(
      id: id,
      word: 'mother',
      meaning: 'mẹ',
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: isActive,
    );

void main() {
  const planner = ReminderPlanner();

  group('planDueReminders', () {
    test('không có từ nào → rỗng', () {
      final result = planner.planDueReminders(
        now: _vn(_todayVn, 7),
        dueDates: [],
      );
      expect(result, isEmpty);
    });

    test('now 07:00 + từ quá hạn → nhắc hôm nay 08:00 đúng N', () {
      final result = planner.planDueReminders(
        now: _vn(_todayVn, 7),
        dueDates: [_vn(DateTime.utc(2026, 10, 1), 0)],
      );
      expect(result.length, 1);
      expect(result.single.id, ReminderConstants.dueReminderBaseId);
      expect(result.single.scheduledAt, _vn(_todayVn, 8));
      expect(result.single.body,
          'Hôm nay có 1 từ cần ôn. Ôn ngay để không quên nhé!');
    });

    test('now 09:00 → không nhắc hôm nay nhưng nhắc ngày mai với số dồn', () {
      final result = planner.planDueReminders(
        now: _vn(_todayVn, 9),
        dueDates: [_vn(DateTime.utc(2026, 10, 1), 0)],
      );
      expect(result.length, 1);
      expect(result.single.id, ReminderConstants.dueReminderBaseId + 1);
      expect(result.single.scheduledAt, _vn(DateTime.utc(2026, 12, 12), 8));
      expect(result.single.body,
          'Hôm nay có 1 từ cần ôn. Ôn ngay để không quên nhé!');
    });

    test('từ đến hạn ngày mai 14:00 → chỉ nhắc ngày mai', () {
      final result = planner.planDueReminders(
        now: _vn(_todayVn, 7),
        dueDates: [_vn(DateTime.utc(2026, 12, 12), 14)],
      );
      expect(result.length, 1);
      expect(result.single.id, ReminderConstants.dueReminderBaseId + 1);
      expect(result.single.scheduledAt, _vn(DateTime.utc(2026, 12, 12), 8));
    });

    test('dồn tích đúng qua các ngày, kể cả từ quá hạn vài tháng', () {
      final result = planner.planDueReminders(
        now: _vn(_todayVn, 7),
        dueDates: [
          _vn(DateTime.utc(2026, 10, 1), 0), // quá hạn 2 tháng
          _vn(DateTime.utc(2026, 12, 12), 14), // ngày mai
          _vn(DateTime.utc(2026, 12, 13), 5), // ngày +2
        ],
      );
      expect(result.length, 3);
      expect(result[0].id, ReminderConstants.dueReminderBaseId);
      expect(result[0].scheduledAt, _vn(_todayVn, 8));
      expect(result[0].body,
          'Hôm nay có 1 từ cần ôn. Ôn ngay để không quên nhé!');
      expect(result[1].id, ReminderConstants.dueReminderBaseId + 1);
      expect(result[1].scheduledAt, _vn(DateTime.utc(2026, 12, 12), 8));
      expect(result[1].body,
          'Hôm nay có 2 từ cần ôn. Ôn ngay để không quên nhé!');
      expect(result[2].id, ReminderConstants.dueReminderBaseId + 2);
      expect(result[2].scheduledAt, _vn(DateTime.utc(2026, 12, 13), 8));
      expect(result[2].body,
          'Hôm nay có 3 từ cần ôn. Ôn ngay để không quên nhé!');
    });

    test('biên ngày VN: 16:59:59Z và 17:00:00Z thuộc 2 ngày khác nhau', () {
      final result = planner.planDueReminders(
        now: _vn(DateTime.utc(2026, 12, 10), 7),
        dueDates: [
          DateTime.utc(2026, 12, 10, 16, 59, 59), // VN 12-10 23:59:59
          DateTime.utc(2026, 12, 10, 17, 0, 0), // VN 12-11 00:00:00
        ],
      );
      expect(result.length, 2);
      expect(result[0].id, ReminderConstants.dueReminderBaseId);
      expect(result[0].scheduledAt, _vn(DateTime.utc(2026, 12, 10), 8));
      expect(result[0].body,
          'Hôm nay có 1 từ cần ôn. Ôn ngay để không quên nhé!');
      expect(result[1].id, ReminderConstants.dueReminderBaseId + 1);
      expect(result[1].scheduledAt, _vn(DateTime.utc(2026, 12, 11), 8));
      expect(result[1].body,
          'Hôm nay có 2 từ cần ôn. Ôn ngay để không quên nhé!');
    });

    test('đúng 08:00:00 vẫn tính trong ngày đó', () {
      final result = planner.planDueReminders(
        now: _vn(_todayVn, 7),
        dueDates: [_vn(_todayVn, 8)],
      );
      expect(result.length, 1);
      expect(result.single.id, ReminderConstants.dueReminderBaseId);
      expect(result.single.scheduledAt, _vn(_todayVn, 8));
    });

    test('từ đến hạn ngày thứ 7 (ngoài horizon) → không nhắc', () {
      final result = planner.planDueReminders(
        now: _vn(_todayVn, 7),
        dueDates: [_vn(DateTime.utc(2026, 12, 18), 10)],
      );
      expect(result, isEmpty);
    });

    test('giờ phát ≤ now → không nhắc hôm nay', () {
      final result = planner.planDueReminders(
        now: _vn(_todayVn, 8),
        dueDates: [_vn(DateTime.utc(2026, 10, 1), 0)],
      );
      expect(result.length, 1);
      expect(result.single.id, ReminderConstants.dueReminderBaseId + 1);
      expect(result.single.scheduledAt, _vn(DateTime.utc(2026, 12, 12), 8));
    });
  });

  group('planStreakReminder', () {
    test('streak 0 → không nhắc', () {
      final result = planner.planStreakReminder(
        now: _vn(_todayVn, 7),
        currentStreak: 0,
        lastStudyDate: _vn(DateTime.utc(2026, 12, 10), 9),
      );
      expect(result, isNull);
    });

    test('lastStudyDate null → không nhắc', () {
      final result = planner.planStreakReminder(
        now: _vn(_todayVn, 7),
        currentStreak: 5,
        lastStudyDate: null,
      );
      expect(result, isNull);
    });

    test('lastStudyDate cách 2 ngày → streak đứt, không nhắc', () {
      final result = planner.planStreakReminder(
        now: _vn(_todayVn, 7),
        currentStreak: 5,
        lastStudyDate: _vn(DateTime.utc(2026, 12, 9), 9),
      );
      expect(result, isNull);
    });

    test('đã học hôm nay → nhắc 20:00 ngày mai (nội dung đúng)', () {
      final result = planner.planStreakReminder(
        now: _vn(_todayVn, 7),
        currentStreak: 5,
        lastStudyDate: _vn(_todayVn, 9),
      );
      expect(result, isNotNull);
      expect(result!.id, ReminderConstants.streakReminderId);
      expect(result.scheduledAt, _vn(DateTime.utc(2026, 12, 12), 20));
      expect(result.body, 'Mai nhớ học để giữ chuỗi 5 ngày nhé!');
    });

    test('chưa học hôm nay + now 19:00 → nhắc 20:00 hôm nay', () {
      final result = planner.planStreakReminder(
        now: _vn(_todayVn, 19),
        currentStreak: 5,
        lastStudyDate: _vn(DateTime.utc(2026, 12, 10), 9),
      );
      expect(result, isNotNull);
      expect(result!.id, ReminderConstants.streakReminderId);
      expect(result.scheduledAt, _vn(_todayVn, 20));
      expect(result.body, 'Giữ chuỗi 5 ngày của bạn nhé! Hôm nay bạn chưa học.');
    });

    test('chưa học hôm nay + now 21:00 → không nhắc', () {
      final result = planner.planStreakReminder(
        now: _vn(_todayVn, 21),
        currentStreak: 5,
        lastStudyDate: _vn(DateTime.utc(2026, 12, 10), 9),
      );
      expect(result, isNull);
    });

    test('biên 16:59Z/17:00Z của "hôm nay"', () {
      // VN 12-10 23:59:59 → vẫn là hôm nay 12-10 → nhắc 20:00 ngày mai.
      final beforeMidnight = planner.planStreakReminder(
        now: DateTime.utc(2026, 12, 10, 16, 59, 59),
        currentStreak: 5,
        lastStudyDate: _vn(DateTime.utc(2026, 12, 10), 10),
      );
      expect(beforeMidnight, isNotNull);
      expect(
          beforeMidnight!.scheduledAt, _vn(DateTime.utc(2026, 12, 11), 20));

      // VN 12-11 00:00:00 → sang ngày mới, chưa học → nhắc 20:00 hôm nay.
      final afterMidnight = planner.planStreakReminder(
        now: DateTime.utc(2026, 12, 10, 17, 0, 0),
        currentStreak: 5,
        lastStudyDate: _vn(DateTime.utc(2026, 12, 10), 10),
      );
      expect(afterMidnight, isNotNull);
      expect(afterMidnight!.scheduledAt, _vn(_todayVn, 20));
    });

    test('lastStudyDate ở tương lai → coi như đã học hôm nay, nhắc mai 20:00',
        () {
      final result = planner.planStreakReminder(
        now: _vn(_todayVn, 7),
        currentStreak: 5,
        lastStudyDate: _vn(DateTime.utc(2026, 12, 12), 10),
      );
      expect(result, isNotNull);
      expect(result!.id, ReminderConstants.streakReminderId);
      expect(result.scheduledAt, _vn(DateTime.utc(2026, 12, 12), 20));
      expect(result.body, 'Mai nhớ học để giữ chuỗi 5 ngày nhé!');
    });
  });

  group('planReminders (gộp)', () {
    test('sắp xếp theo scheduledAt tăng dần', () {
      final result = planner.planReminders(
        now: _vn(_todayVn, 7),
        dueDates: [
          _vn(DateTime.utc(2026, 12, 12), 14),
          _vn(DateTime.utc(2026, 10, 1), 0),
        ],
        currentStreak: 5,
        lastStudyDate: _vn(_todayVn, 9),
      );
      for (var i = 0; i < result.length - 1; i++) {
        expect(
          result[i].scheduledAt.isBefore(result[i + 1].scheduledAt) ||
              result[i].scheduledAt == result[i + 1].scheduledAt,
          isTrue,
        );
      }
    });

    test('id không trùng', () {
      final result = planner.planReminders(
        now: _vn(_todayVn, 7),
        dueDates: [
          _vn(DateTime.utc(2026, 10, 1), 0),
          _vn(DateTime.utc(2026, 12, 12), 14),
        ],
        currentStreak: 5,
        lastStudyDate: _vn(_todayVn, 9),
      );
      final ids = result.map((r) => r.id).toSet();
      expect(ids.length, result.length);
    });

    test('mọi scheduledAt > now', () {
      final now = _vn(_todayVn, 7);
      final result = planner.planReminders(
        now: now,
        dueDates: [_vn(DateTime.utc(2026, 10, 1), 0)],
        currentStreak: 5,
        lastStudyDate: _vn(_todayVn, 9),
      );
      for (final r in result) {
        expect(r.scheduledAt.isAfter(now), isTrue);
      }
    });

    test('tổng ≤ horizon + 1 (7 nhắc từ + 1 streak)', () {
      // Một từ đến hạn mỗi ngày VN trong horizon → count tăng dần 1..7
      // → đủ 7 nhắc từ + 1 nhắc streak = 8 (chạm trần).
      final duePerDay = [
        for (var k = 0; k < ReminderConstants.reminderHorizonDays; k++)
          _vn(DateTime.utc(2026, 12, 11 + k), 10),
      ];
      final result = planner.planReminders(
        now: _vn(_todayVn, 7),
        dueDates: duePerDay,
        currentStreak: 5,
        lastStudyDate: _vn(_todayVn, 9),
      );
      expect(
        result.length,
        lessThanOrEqualTo(ReminderConstants.reminderHorizonDays + 1),
      );
      expect(result.length, 8);
    });

    test('gộp đủ cả nhắc từ lẫn nhắc streak, hòa theo id', () {
      final result = planner.planReminders(
        now: _vn(_todayVn, 7),
        dueDates: [_vn(DateTime.utc(2026, 10, 1), 0)],
        currentStreak: 5,
        lastStudyDate: _vn(_todayVn, 9),
      );
      expect(
        result.map((r) => r.kind),
        containsAll([ReminderKind.due, ReminderKind.streak]),
      );
      // Nhắc từ hôm nay 08:00 (id base) trước nhắc streak ngày mai 20:00.
      expect(result.first.kind, ReminderKind.due);
      expect(result.last.kind, ReminderKind.streak);
      expect(result.first.scheduledAt, _vn(_todayVn, 8));
      expect(result.last.scheduledAt, _vn(DateTime.utc(2026, 12, 12), 20));
      expect(result.first.id, ReminderConstants.dueReminderBaseId);
      expect(result.last.id, ReminderConstants.streakReminderId);
    });
  });

  group('id ổn định (đóng băng cho P10-5)', () {
    test('nhắc từ: id = dueReminderBaseId + offset ngày VN', () {
      final result = planner.planDueReminders(
        now: _vn(_todayVn, 7),
        dueDates: [
          _vn(DateTime.utc(2026, 10, 1), 0),
          _vn(DateTime.utc(2026, 12, 12), 14),
          _vn(DateTime.utc(2026, 12, 13), 5),
        ],
      );
      expect(
        result.map((r) => r.id).toList(),
        [
          ReminderConstants.dueReminderBaseId,
          ReminderConstants.dueReminderBaseId + 1,
          ReminderConstants.dueReminderBaseId + 2,
        ],
      );
    });

    test('nhắc streak: id = streakReminderId', () {
      final result = planner.planStreakReminder(
        now: _vn(_todayVn, 7),
        currentStreak: 5,
        lastStudyDate: _vn(_todayVn, 9),
      );
      expect(result!.id, ReminderConstants.streakReminderId);
    });
  });

  group('chuẩn hóa múi giờ', () {
    test('cùng thời điểm truyền UTC và local cho kết quả bằng nhau', () {
      final utcNow = DateTime.utc(2026, 12, 11, 0, 0, 0); // VN 07:00
      final utcDue = DateTime.utc(2026, 12, 1, 0, 0, 0);
      final utcLast = DateTime.utc(2026, 12, 10, 3, 0, 0); // VN 12-10 10:00
      final localNow =
          DateTime.fromMillisecondsSinceEpoch(utcNow.millisecondsSinceEpoch);
      final localDue =
          DateTime.fromMillisecondsSinceEpoch(utcDue.millisecondsSinceEpoch);
      final localLast =
          DateTime.fromMillisecondsSinceEpoch(utcLast.millisecondsSinceEpoch);

      final fromUtc = planner.planReminders(
        now: utcNow,
        dueDates: [utcDue],
        currentStreak: 5,
        lastStudyDate: utcLast,
      );
      final fromLocal = planner.planReminders(
        now: localNow,
        dueDates: [localDue],
        currentStreak: 5,
        lastStudyDate: localLast,
      );
      expect(fromLocal, fromUtc);
    });
  });

  group('dueDatesOfActiveWords', () {
    test('từ bị ẩn (isActive=false) → loại bỏ', () {
      final result = dueDatesOfActiveWords(
        progress: [_progress('w1', 'family', _vn(_todayVn, 12))],
        activeVocabs: [_vocab('w1', 'family', isActive: false)],
        activeTopics: [_topic('family')],
      );
      expect(result, isEmpty);
    });

    test('chủ đề bị ẩn → loại bỏ', () {
      final result = dueDatesOfActiveWords(
        progress: [_progress('w1', 'hidden', _vn(_todayVn, 12))],
        activeVocabs: [_vocab('w1', 'hidden')],
        activeTopics: [_topic('family')],
      );
      expect(result, isEmpty);
    });

    test('tiến độ mồ côi (từ đã ẩn/xóa) → bỏ qua', () {
      final result = dueDatesOfActiveWords(
        progress: [_progress('ghost', 'family', _vn(_todayVn, 12))],
        activeVocabs: [_vocab('w1', 'family')],
        activeTopics: [_topic('family')],
      );
      expect(result, isEmpty);
    });

    test('danh sách rỗng → rỗng', () {
      final result = dueDatesOfActiveWords(
        progress: [],
        activeVocabs: [],
        activeTopics: [],
      );
      expect(result, isEmpty);
    });
  });
}
