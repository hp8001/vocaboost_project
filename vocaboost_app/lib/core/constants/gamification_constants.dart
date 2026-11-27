/// Cấu hình Gamification (XP, Level, Streak, Mục tiêu ngày, Huy hiệu).
///
/// Nguồn sự thật: docs/master_plan_v33.json > xp_gamification.
/// Không rải số trong code (quy tắc dự án).
abstract final class GamificationConstants {
  GamificationConstants._();

  // ── Bảng XP (xp_table) ──
  /// XP mỗi từ mới học trong phiên `learn`.
  static const int learnNewWordXp = 10;

  /// XP cho rating Again (1) trong phiên `review`.
  static const int reviewAgainXp = 1;
  /// XP cho rating Hard (2) trong phiên `review`.
  static const int reviewHardXp = 5;
  /// XP cho rating Good (3) trong phiên `review`.
  static const int reviewGoodXp = 5;
  /// XP cho rating Easy (4) trong phiên `review`.
  static const int reviewEasyXp = 8;

  /// XP mỗi câu ĐÚNG trên từ ĐÃ ĐẾN HẠN trong phiên `quiz`.
  static const int quizCorrectDueXp = 5;
  /// XP mỗi câu SAI trong phiên `quiz`.
  static const int quizWrongXp = 1;

  /// Thưởng đạt mục tiêu ngày (cộng vào totalXP, không vào xpEarned).
  static const int dailyGoalAchievedXp = 20;
  /// Thưởng streak chạm mốc 7 ngày.
  static const int streakMilestone7Xp = 50;
  /// Thưởng streak chạm mốc 30 ngày.
  static const int streakMilestone30Xp = 200;
  /// Thưởng hoàn thành một chủ đề.
  static const int topicCompletedXp = 100;

  // ── Trần / ràng buộc ──
  /// Trần XP mỗi từ trong một phiên (xpEarned ≤ wordsStudied × maxXpPerWord).
  static const int maxXpPerWord = 15;
  /// Trần durationSeconds của bản ghi phiên.
  static const int maxSessionDurationSeconds = 21600;

  // ── Mốc streak ──
  static const int streakMilestone7Days = 7;
  static const int streakMilestone30Days = 30;

  // ── Rating FSRS (khớp thẻ Flashcard): 1=Again, 2=Hard, 3=Good, 4=Easy ──
  static const int ratingAgain = 1;
  static const int ratingHard = 2;
  static const int ratingGood = 3;
  static const int ratingEasy = 4;

  // ── Ngưỡng Level (level_xp_thresholds) ──
  /// 15 mức; level = số ngưỡng ≤ totalXP, kẹp [1, 15].
  static const List<int> levelXpThresholds = <int>[
    0,
    100,
    250,
    500,
    900,
    1400,
    2000,
    2800,
    3800,
    5000,
    6500,
    8500,
    11000,
    14000,
    18000,
  ];
}
