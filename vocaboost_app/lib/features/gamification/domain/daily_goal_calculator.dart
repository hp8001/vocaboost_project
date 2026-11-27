import '../../../core/constants/gamification_constants.dart';

/// Tính thưởng đạt mục tiêu ngày (+20).
///
/// Chỉ thưởng khi phiên này LÀM lần đầu tiên vượt ngưỡng
/// (trước < dailyGoal ≤ sau). Phiên review/quiz không đóng góp tiến độ
/// (gọi với learnedInSession = 0).
class DailyGoalCalculator {
  const DailyGoalCalculator();

  int bonus({
    required int learnedBefore,
    required int learnedInSession,
    required int dailyGoal,
  }) {
    if (dailyGoal <= 0) return 0;
    if (learnedBefore >= dailyGoal) return 0;
    if (learnedBefore + learnedInSession >= dailyGoal) {
      return GamificationConstants.dailyGoalAchievedXp;
    }
    return 0;
  }
}
