import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/gamification_constants.dart';
import 'package:vocaboost_app/features/gamification/domain/daily_goal_calculator.dart';

void main() {
  const calculator = DailyGoalCalculator();

  group('DailyGoalCalculator.bonus', () {
    test('9+1 → 20 (vượt ngưỡng ngay trong phiên)', () {
      expect(
        calculator.bonus(learnedBefore: 9, learnedInSession: 1, dailyGoal: 10),
        GamificationConstants.dailyGoalAchievedXp,
      );
    });

    test('0+10 → 20', () {
      expect(
        calculator.bonus(learnedBefore: 0, learnedInSession: 10, dailyGoal: 10),
        GamificationConstants.dailyGoalAchievedXp,
      );
    });

    test('trước đã đạt → 0', () {
      expect(
        calculator.bonus(learnedBefore: 10, learnedInSession: 5, dailyGoal: 10),
        0,
      );
      expect(
        calculator.bonus(learnedBefore: 12, learnedInSession: 0, dailyGoal: 10),
        0,
      );
    });

    test('chưa vượt → 0', () {
      expect(
        calculator.bonus(learnedBefore: 2, learnedInSession: 3, dailyGoal: 10),
        0,
      );
    });

    test('dailyGoal ≤ 0 → 0', () {
      expect(
        calculator.bonus(learnedBefore: 0, learnedInSession: 10, dailyGoal: 0),
        0,
      );
      expect(
        calculator.bonus(learnedBefore: 0, learnedInSession: 10, dailyGoal: -1),
        0,
      );
    });

    test('phiên review/quiz (learnedInSession = 0) → 0', () {
      expect(
        calculator.bonus(learnedBefore: 9, learnedInSession: 0, dailyGoal: 10),
        0,
      );
    });
  });
}
