import 'dart:math' as math;

import '../../../core/constants/gamification_constants.dart';
import '../../../core/utils/date_utils.dart';

/// Kết quả áp dụng một phiên học vào trạng thái streak.
class StreakResult {
  const StreakResult({
    required this.currentStreak,
    required this.longestStreak,
    required this.lastStudyDate,
    required this.milestoneXp,
  });

  final int currentStreak;
  final int longestStreak;
  final DateTime? lastStudyDate;

  /// Thưởng mốc (50 hoặc 200) chỉ khi streak TĂNG tới đúng mốc; ngược lại 0.
  final int milestoneXp;
}

/// Quản lý streak (chuỗi ngày học liên tiếp) theo giờ Việt Nam (UTC+7).
///
/// Quy tắc (plan v33 > xp_gamification.streak_logic):
/// - Mọi phiên có ≥ 1 từ đều tính (wordsStudied < 1 → không đổi gì).
/// - Chưa từng học → 1; cùng ngày → giữ; hôm qua → +1; cách ≥ 2 ngày → 1.
/// - Đồng hồ lùi (phiên cũ hơn lastStudyDate) → coi như cùng ngày, KHÔNG
///   lùi lastStudyDate.
/// - Thưởng mốc 7/30 chỉ khi streak TĂNG tới đúng mốc.
class StreakManager {
  const StreakManager();

  /// Áp dụng phiên học: [sessionDate] = finishedAt của phiên (UTC).
  StreakResult applySession({
    required DateTime sessionDate,
    required int wordsStudied,
    DateTime? lastStudyDate,
    int currentStreak = 0,
    int longestStreak = 0,
  }) {
    if (wordsStudied < 1) {
      return StreakResult(
        currentStreak: currentStreak,
        longestStreak: longestStreak,
        lastStudyDate: lastStudyDate,
        milestoneXp: 0,
      );
    }

    final today = startOfVietnamDayUtc(sessionDate);

    if (lastStudyDate == null) {
      const newStreak = 1;
      return StreakResult(
        currentStreak: newStreak,
        longestStreak: math.max(longestStreak, newStreak),
        lastStudyDate: today,
        milestoneXp: 0,
      );
    }

    final diff = vietnamDayDifference(
      today,
      startOfVietnamDayUtc(lastStudyDate),
    );

    if (diff <= 0) {
      // Cùng ngày hoặc đồng hồ lùi: giữ nguyên, không lùi lastStudyDate.
      return StreakResult(
        currentStreak: currentStreak,
        longestStreak: longestStreak,
        lastStudyDate: lastStudyDate,
        milestoneXp: 0,
      );
    }

    if (diff == 1) {
      // Liên tiếp: hôm qua → +1.
      final newStreak = currentStreak + 1;
      return StreakResult(
        currentStreak: newStreak,
        longestStreak: math.max(longestStreak, newStreak),
        lastStudyDate: today,
        milestoneXp: _milestoneXp(newStreak, currentStreak),
      );
    }

    // Bỏ ≥ 2 ngày → về 1.
    const newStreak = 1;
    return StreakResult(
      currentStreak: newStreak,
      longestStreak: math.max(longestStreak, newStreak),
      lastStudyDate: today,
      milestoneXp: 0,
    );
  }

  int _milestoneXp(int newStreak, int previousStreak) {
    if (previousStreak < GamificationConstants.streakMilestone7Days &&
        newStreak == GamificationConstants.streakMilestone7Days) {
      return GamificationConstants.streakMilestone7Xp;
    }
    if (previousStreak < GamificationConstants.streakMilestone30Days &&
        newStreak == GamificationConstants.streakMilestone30Days) {
      return GamificationConstants.streakMilestone30Xp;
    }
    return 0;
  }

  /// Streak hiệu lực để hiển thị: 0 nếu chưa từng học hoặc cách hôm nay
  /// ≥ 2 ngày; ngược lại trả [currentStreak] (kể cả khi lastStudyDate ở
  /// tương lai — đồng hồ lùi — để không làm mất chuỗi hiển thị).
  int effectiveStreak({
    DateTime? lastStudyDate,
    required int currentStreak,
    required DateTime now,
  }) {
    if (lastStudyDate == null) return 0;
    final diff = vietnamDayDifference(
      startOfVietnamDayUtc(now),
      startOfVietnamDayUtc(lastStudyDate),
    );
    if (diff >= 2) return 0;
    return currentStreak;
  }
}
