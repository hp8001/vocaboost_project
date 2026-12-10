import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/gamification/domain/daily_goal_progress.dart';

void main() {
  group('DailyGoalProgress', () {
    test('0/10: fraction 0, chưa đạt', () {
      final p = DailyGoalProgress.of(learnedToday: 0, dailyGoal: 10)!;
      expect(p.fraction, 0);
      expect(p.achieved, isFalse);
    });

    test('5/10: fraction 0.5, chưa đạt', () {
      final p = DailyGoalProgress.of(learnedToday: 5, dailyGoal: 10)!;
      expect(p.fraction, 0.5);
      expect(p.achieved, isFalse);
    });

    test('10/10: fraction 1, đạt', () {
      final p = DailyGoalProgress.of(learnedToday: 10, dailyGoal: 10)!;
      expect(p.fraction, 1);
      expect(p.achieved, isTrue);
    });

    test('12/10: vượt mục tiêu, fraction kẹp 1, đạt', () {
      final p = DailyGoalProgress.of(learnedToday: 12, dailyGoal: 10)!;
      expect(p.fraction, 1);
      expect(p.achieved, isTrue);
    });

    test('dailyGoal 0 → null (không hợp lệ)', () {
      expect(DailyGoalProgress.of(learnedToday: 0, dailyGoal: 0), isNull);
    });

    test('dailyGoal âm → null (không hợp lệ)', () {
      expect(DailyGoalProgress.of(learnedToday: 5, dailyGoal: -3), isNull);
    });
  });
}
