import 'badge_definition.dart';

/// Kiểm tra huy hiệu nào được trao sau một phiên học.
///
/// Quyết định P8-1a:
/// - `words_learned`: totalWordsLearned (sau phiên) ≥ conditionValue.
/// - `streak`: currentStreak (sau phiên) ≥ conditionValue.
/// - `topic_done`: số chủ đề hoàn thành trong phiên ≥ conditionValue
///   (conditionValue > 1 CHƯA hỗ trợ → bỏ qua, không ném lỗi).
/// - `pronunciation`: bestPronunciationScore (điểm phát âm tốt nhất trong phiên
///   sau khi nghiệm) ≥ conditionValue.
/// - conditionType lạ: bỏ qua, không ném lỗi.
/// - Không trao trùng huy hiệu đã có; trả theo đúng thứ tự badges_master.
class BadgeChecker {
  const BadgeChecker();

  List<BadgeDefinition> check({
    required List<BadgeDefinition> badgeMaster,
    required Set<String> ownedBadgeIds,
    required int totalWordsLearned,
    required int currentStreak,
    required int topicsCompletedInSession,
    int bestPronunciationScore = 0,
  }) {
    final earned = <BadgeDefinition>[];
    for (final badge in badgeMaster) {
      if (ownedBadgeIds.contains(badge.id)) continue;
      if (_isEarned(
            badge,
            totalWordsLearned: totalWordsLearned,
            currentStreak: currentStreak,
            topicsCompletedInSession: topicsCompletedInSession,
            bestPronunciationScore: bestPronunciationScore,
          )) {
        earned.add(badge);
      }
    }
    return earned;
  }

  bool _isEarned(
    BadgeDefinition badge, {
    required int totalWordsLearned,
    required int currentStreak,
    required int topicsCompletedInSession,
    required int bestPronunciationScore,
  }) {
    switch (badge.conditionType) {
      case 'words_learned':
        return totalWordsLearned >= badge.conditionValue;
      case 'streak':
        return currentStreak >= badge.conditionValue;
      case 'topic_done':
        if (badge.conditionValue > 1) return false;
        return topicsCompletedInSession >= badge.conditionValue;
      case 'pronunciation':
        return bestPronunciationScore >= badge.conditionValue;
      default:
        // conditionType lạ: bỏ qua, không ném lỗi.
        return false;
    }
  }
}
