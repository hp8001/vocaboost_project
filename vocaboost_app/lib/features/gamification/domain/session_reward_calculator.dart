import '../../../core/constants/gamification_constants.dart';
import '../../learning/domain/session_summary.dart';
import '../../statistics/domain/study_session.dart';
import 'badge_checker.dart';
import 'badge_definition.dart';
import 'daily_goal_calculator.dart';
import 'level_calculator.dart';
import 'session_record_builder.dart';
import 'streak_manager.dart';

/// Ảnh chụp các giá trị gamification của hồ sơ users/{uid} liên quan đến
/// việc tính thưởng. Tách khỏi UserProfile để domain thuần gọn, dễ test
/// (UserProfile mang nhiều trường không liên quan: uid/email/role/weeklyXP/…).
class GamificationStats {
  const GamificationStats({
    required this.totalXP,
    required this.currentStreak,
    required this.longestStreak,
    required this.lastStudyDate,
    required this.totalWordsLearned,
    required this.dailyGoal,
  });

  final int totalXP;
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastStudyDate;
  final int totalWordsLearned;
  final int dailyGoal;
}

/// Loại điểm thưởng (chỉ cộng vào totalXP, không vào xpEarned).
enum XpBonusType { dailyGoal, streakMilestone, topicCompleted }

/// Kết quả ghép toàn bộ tính toán thưởng cho một phiên học.
class SessionRewardResult {
  const SessionRewardResult({
    required this.sessionRecord,
    required this.xpEarned,
    required this.bonusXp,
    required this.totalXpGain,
    required this.newTotalXP,
    required this.newLevel,
    required this.leveledUp,
    required this.newStreak,
    required this.newLongestStreak,
    required this.newLastStudyDate,
    required this.wordsLearnedDelta,
    required this.newBadges,
  });

  /// Bản ghi phiên để ghi lên Firestore; null nếu wordsStudied < 1.
  final StudySession? sessionRecord;

  /// XP từ từ vựng (0..wordsStudied×15), không gồm thưởng.
  final int xpEarned;

  /// Thưởng tách theo loại.
  final Map<XpBonusType, int> bonusXp;

  /// xpEarned + tổng thưởng.
  final int totalXpGain;

  final int newTotalXP;
  final int newLevel;
  final bool leveledUp;
  final int newStreak;
  final int newLongestStreak;
  final DateTime? newLastStudyDate;

  /// Tăng thêm totalWordsLearned (wordsStudied của phiên learn, 0 nếu khác).
  final int wordsLearnedDelta;

  /// Huy hiệu mới (chưa có trước phiên), theo thứ tự badges_master.
  final List<BadgeDefinition> newBadges;
}

/// Ghép các bộ phận gamification thuần để tính kết quả sau một phiên học.
///
/// Không ghi Firestore, không gọi DateTime.now() bên trong — mọi giá trị
/// thời gian được truyền vào (session timestamps, lastStudyDate).
class SessionRewardCalculator {
  const SessionRewardCalculator();

  SessionRewardResult calculate({
    required SessionSummary summary,
    required GamificationStats stats,
    required int learnedTodayBefore,
    required List<BadgeDefinition> badgeMaster,
    required Set<String> ownedBadgeIds,
  }) {
    // 1. Bản ghi phiên + XP từ từ vựng.
    final sessionRecord = const SessionRecordBuilder().build(summary);
    final xpEarned = sessionRecord?.xpEarned ?? 0;

    // 2. Chỉ phiên learn làm tăng totalWordsLearned.
    final wordsLearnedDelta = summary.sessionType == SessionType.learn
        ? summary.wordsStudied
        : 0;

    // 3. Streak (mọi phiên có ≥ 1 từ đều tính).
    final streak = const StreakManager().applySession(
      sessionDate: summary.finishedAt,
      wordsStudied: summary.wordsStudied,
      lastStudyDate: stats.lastStudyDate,
      currentStreak: stats.currentStreak,
      longestStreak: stats.longestStreak,
    );

    // 4. Mục tiêu ngày: chỉ phiên learn đóng góp tiến độ.
    final learnedInSession = summary.sessionType == SessionType.learn
        ? summary.wordsStudied
        : 0;
    final dailyGoalBonus = const DailyGoalCalculator().bonus(
      learnedBefore: learnedTodayBefore,
      learnedInSession: learnedInSession,
      dailyGoal: stats.dailyGoal,
    );

    // 5. Hoàn thành chủ đề (cờ do controller P8-1b đặt).
    final topicBonus =
        summary.topicCompleted ? GamificationConstants.topicCompletedXp : 0;

    // 6. Tổng hợp.
    final bonusXp = <XpBonusType, int>{
      XpBonusType.dailyGoal: dailyGoalBonus,
      XpBonusType.streakMilestone: streak.milestoneXp,
      XpBonusType.topicCompleted: topicBonus,
    };
    final totalXpGain = xpEarned + dailyGoalBonus + streak.milestoneXp + topicBonus;
    final newTotalXP = stats.totalXP + totalXpGain;

    // 7. Level + cờ lên cấp.
    final levelCalculator = const LevelCalculator();
    final beforeLevel = levelCalculator.progressFor(stats.totalXP).level;
    final afterProgress = levelCalculator.progressFor(newTotalXP);

    // 8. Huy hiệu.
    final newTotalWordsLearned = stats.totalWordsLearned + wordsLearnedDelta;
    final newBadges = const BadgeChecker().check(
      badgeMaster: badgeMaster,
      ownedBadgeIds: ownedBadgeIds,
      totalWordsLearned: newTotalWordsLearned,
      currentStreak: streak.currentStreak,
      topicsCompletedInSession: summary.topicCompleted ? 1 : 0,
      bestPronunciationScore: summary.bestPronunciationScore,
    );

    return SessionRewardResult(
      sessionRecord: sessionRecord,
      xpEarned: xpEarned,
      bonusXp: bonusXp,
      totalXpGain: totalXpGain,
      newTotalXP: newTotalXP,
      newLevel: afterProgress.level,
      leveledUp: afterProgress.level > beforeLevel,
      newStreak: streak.currentStreak,
      newLongestStreak: streak.longestStreak,
      newLastStudyDate: streak.lastStudyDate,
      wordsLearnedDelta: wordsLearnedDelta,
      newBadges: newBadges,
    );
  }
}
