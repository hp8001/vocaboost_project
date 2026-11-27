import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/gamification_constants.dart';
import 'package:vocaboost_app/core/utils/date_utils.dart';
import 'package:vocaboost_app/features/gamification/domain/streak_manager.dart';

void main() {
  const manager = StreakManager();

  // Mốc UTC tương ứng 00:00 UTC+7 của ngày y-m-d.
  DateTime dayStartUtc(int y, int m, int d) =>
      startOfVietnamDayUtc(DateTime.utc(y, m, d, 2));

  group('StreakManager.applySession', () {
    test('chưa từng học → 1, lastStudyDate = hôm nay', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 27),
        wordsStudied: 5,
      );
      expect(r.currentStreak, 1);
      expect(r.longestStreak, 1);
      expect(r.lastStudyDate, dayStartUtc(2026, 11, 27));
      expect(r.milestoneXp, 0);
    });

    test('cùng ngày → giữ nguyên, không thưởng', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 27),
        wordsStudied: 5,
        lastStudyDate: dayStartUtc(2026, 11, 27),
        currentStreak: 5,
        longestStreak: 5,
      );
      expect(r.currentStreak, 5);
      expect(r.lastStudyDate, dayStartUtc(2026, 11, 27));
      expect(r.milestoneXp, 0);
    });

    test('liên tiếp (hôm qua) → +1, cập nhật longestStreak', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 27),
        wordsStudied: 5,
        lastStudyDate: dayStartUtc(2026, 11, 26),
        currentStreak: 2,
        longestStreak: 5,
      );
      expect(r.currentStreak, 3);
      expect(r.longestStreak, 5);
      expect(r.lastStudyDate, dayStartUtc(2026, 11, 27));
    });

    test('bỏ 2 ngày → về 1, longestStreak giữ nguyên', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 27),
        wordsStudied: 5,
        lastStudyDate: dayStartUtc(2026, 11, 25),
        currentStreak: 4,
        longestStreak: 10,
      );
      expect(r.currentStreak, 1);
      expect(r.longestStreak, 10);
      expect(r.lastStudyDate, dayStartUtc(2026, 11, 27));
    });

    test('phiên qua nửa đêm UTC+7 (23:59 → 00:01) → +1', () {
      // 23:59 VN ngày 26 = 16:59Z ngày 26; 00:01 VN ngày 27 = 17:01Z ngày 26.
      final r = manager.applySession(
        sessionDate: DateTime.utc(2026, 11, 26, 17, 1),
        wordsStudied: 3,
        lastStudyDate: DateTime.utc(2026, 11, 26, 16, 59),
        currentStreak: 1,
        longestStreak: 1,
      );
      expect(r.currentStreak, 2);
      expect(r.lastStudyDate, dayStartUtc(2026, 11, 27));
    });

    test('mốc 7: streak 6→7 thưởng 50 đúng một lần', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 27),
        wordsStudied: 3,
        lastStudyDate: dayStartUtc(2026, 11, 26),
        currentStreak: 6,
        longestStreak: 6,
      );
      expect(r.currentStreak, 7);
      expect(r.milestoneXp, GamificationConstants.streakMilestone7Xp);
    });

    test('mốc 7 không lặp khi học thêm cùng ngày', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 27),
        wordsStudied: 3,
        lastStudyDate: dayStartUtc(2026, 11, 27),
        currentStreak: 7,
        longestStreak: 7,
      );
      expect(r.currentStreak, 7);
      expect(r.milestoneXp, 0);
    });

    test('7→8 không thưởng lại', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 27),
        wordsStudied: 3,
        lastStudyDate: dayStartUtc(2026, 11, 26),
        currentStreak: 7,
        longestStreak: 7,
      );
      expect(r.currentStreak, 8);
      expect(r.milestoneXp, 0);
    });

    test('mốc 30: streak 29→30 thưởng 200', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 27),
        wordsStudied: 3,
        lastStudyDate: dayStartUtc(2026, 11, 26),
        currentStreak: 29,
        longestStreak: 29,
      );
      expect(r.currentStreak, 30);
      expect(r.milestoneXp, GamificationConstants.streakMilestone30Xp);
    });

    test('đồng hồ lùi (phiên cũ hơn lastStudyDate) → coi như cùng ngày', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 26),
        wordsStudied: 3,
        lastStudyDate: dayStartUtc(2026, 11, 27), // ở tương lai
        currentStreak: 4,
        longestStreak: 4,
      );
      expect(r.currentStreak, 4);
      expect(r.lastStudyDate, dayStartUtc(2026, 11, 27)); // không lùi
      expect(r.milestoneXp, 0);
    });

    test('wordsStudied < 1 → không đổi gì', () {
      final r = manager.applySession(
        sessionDate: dayStartUtc(2026, 11, 27),
        wordsStudied: 0,
      );
      expect(r.currentStreak, 0);
      expect(r.longestStreak, 0);
      expect(r.lastStudyDate, isNull);
      expect(r.milestoneXp, 0);
    });
  });

  group('StreakManager.effectiveStreak', () {
    test('lastStudyDate null → 0', () {
      expect(
        manager.effectiveStreak(
          lastStudyDate: null,
          currentStreak: 5,
          now: dayStartUtc(2026, 11, 27),
        ),
        0,
      );
    });

    test('cùng ngày / hôm qua → currentStreak', () {
      expect(
        manager.effectiveStreak(
          lastStudyDate: dayStartUtc(2026, 11, 27),
          currentStreak: 5,
          now: dayStartUtc(2026, 11, 27),
        ),
        5,
      );
      expect(
        manager.effectiveStreak(
          lastStudyDate: dayStartUtc(2026, 11, 26),
          currentStreak: 5,
          now: dayStartUtc(2026, 11, 27),
        ),
        5,
      );
    });

    test('cách ≥ 2 ngày → 0', () {
      expect(
        manager.effectiveStreak(
          lastStudyDate: dayStartUtc(2026, 11, 25),
          currentStreak: 5,
          now: dayStartUtc(2026, 11, 27),
        ),
        0,
      );
    });

    test('lastStudyDate ở tương lai (đồng hồ lùi) → currentStreak, không về 0',
        () {
      expect(
        manager.effectiveStreak(
          lastStudyDate: dayStartUtc(2026, 11, 28),
          currentStreak: 5,
          now: dayStartUtc(2026, 11, 27),
        ),
        5,
      );
    });
  });
}
