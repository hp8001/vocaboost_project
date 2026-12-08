import 'dart:math' as math;

import '../../../core/constants/gamification_constants.dart';
import '../../learning/domain/session_summary.dart';

/// Tính XP TỪ TỪ VỰNG của một phiên học (xpEarned).
///
/// Kết quả luôn nằm trong [0, wordsStudied × GamificationConstants.maxXpPerWord]
/// (khớp ràng buộc firestore.rules). KHÔNG gồm điểm thưởng (daily goal,
/// streak milestone, hoàn thành chủ đề) — các phần đó do SessionRewardCalculator
/// cộng riêng vào totalXP.
class XpCalculator {
  const XpCalculator();

  int xpForSession(SessionSummary summary) {
    final rawXp = switch (summary.sessionType) {
      SessionType.learn =>
        summary.wordsStudied * GamificationConstants.learnNewWordXp,
      SessionType.review => _reviewXp(summary.ratingCounts),
      SessionType.quiz =>
        summary.dueCorrectCount * GamificationConstants.quizCorrectDueXp +
            summary.incorrectCount * GamificationConstants.quizWrongXp,
      SessionType.pronunciation => summary.pronunciationXp,
    };
    final maxXp = math.max(
      0,
      summary.wordsStudied * GamificationConstants.maxXpPerWord,
    );
    return math.max(0, math.min(rawXp, maxXp));
  }

  int _reviewXp(Map<int, int> ratingCounts) {
    var total = 0;
    total += (ratingCounts[GamificationConstants.ratingAgain] ?? 0) *
        GamificationConstants.reviewAgainXp;
    total += (ratingCounts[GamificationConstants.ratingHard] ?? 0) *
        GamificationConstants.reviewHardXp;
    total += (ratingCounts[GamificationConstants.ratingGood] ?? 0) *
        GamificationConstants.reviewGoodXp;
    total += (ratingCounts[GamificationConstants.ratingEasy] ?? 0) *
        GamificationConstants.reviewEasyXp;
    return total;
  }
}
