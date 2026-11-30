import '../../learning/domain/word_progress.dart';

/// Một chủ đề được gợi ý ôn tập (P8-3): tỷ lệ đúng gộp + số từ đến hạn.
class TopicSuggestion {
  const TopicSuggestion({
    required this.topicId,
    required this.correctRate,
    required this.dueCount,
  });

  final String topicId;

  /// Tổng correctReviews / tổng totalReviews của các tiến độ thuộc chủ đề.
  final double correctRate;

  /// Số từ có nextReviewDate <= now trong chủ đề.
  final int dueCount;
}

/// Hàm thuần gợi ý chủ đề cần ôn nhất (plan v33 > project_plan tuần 13:
/// "Implement topic suggestion", P10 dùng lại).
///
/// - Chỉ xét chủ đề nằm trong [activeTopicIds] (chủ đề không active bị bỏ qua).
/// - correctRate = Σ correctReviews / Σ totalReviews (gộp tổng, không trung bình
///   từng từ); chỉ xét chủ đề có tổng totalReviews >= 1.
/// - Sắp xếp: tỷ lệ đúng TĂNG DẦN → hòa thì nhiều từ đến hạn hơn xếp trước →
///   hòa tiếp thì theo topicId (ổn định). Trả tối đa [maxResults].
abstract final class TopicSuggestionEngine {
  TopicSuggestionEngine._();

  static const int maxResults = 2;

  static List<TopicSuggestion> suggest({
    required List<WordProgress> progress,
    required Set<String> activeTopicIds,
    required DateTime now,
  }) {
    final nowUtc = now.toUtc();
    final totals = <String, _TopicTotals>{};
    for (final p in progress) {
      if (!activeTopicIds.contains(p.topicId)) continue;
      final acc = totals.putIfAbsent(p.topicId, _TopicTotals.new);
      acc.totalReviews += p.totalReviews;
      acc.correctReviews += p.correctReviews;
      if (!p.nextReviewDate.isAfter(nowUtc)) acc.dueCount++;
    }

    final result = <TopicSuggestion>[];
    for (final entry in totals.entries) {
      final acc = entry.value;
      if (acc.totalReviews < 1) continue;
      result.add(
        TopicSuggestion(
          topicId: entry.key,
          correctRate: acc.correctReviews / acc.totalReviews,
          dueCount: acc.dueCount,
        ),
      );
    }

    result.sort((a, b) {
      final byRate = a.correctRate.compareTo(b.correctRate);
      if (byRate != 0) return byRate;
      final byDue = b.dueCount.compareTo(a.dueCount);
      if (byDue != 0) return byDue;
      return a.topicId.compareTo(b.topicId);
    });

    return result.take(maxResults).toList();
  }
}

class _TopicTotals {
  int totalReviews = 0;
  int correctReviews = 0;
  int dueCount = 0;
}
