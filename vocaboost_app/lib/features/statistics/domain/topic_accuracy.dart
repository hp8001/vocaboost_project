import '../../../core/constants/statistics_constants.dart';
import '../../learning/domain/word_progress.dart';

/// Độ chính xác (accuracy) của một chủ đề: tỷ lệ đúng gộp.
class TopicAccuracy {
  const TopicAccuracy({
    required this.topicId,
    required this.correctRate,
    required this.totalReviews,
  });

  final String topicId;

  /// Σ correctReviews / Σ totalReviews của các tiến độ thuộc chủ đề.
  final double correctRate;

  /// Σ totalReviews (số lượt ôn gộp của chủ đề).
  final int totalReviews;
}

/// Độ chính xác theo chủ đề — gộp tổng đúng như TopicSuggestionEngine
/// (features/statistics/domain/topic_suggestion.dart): Σ correct / Σ total,
/// không trung bình từng từ.
///
/// - Chỉ xét chủ đề nằm trong [activeTopicIds] (chủ đề không active bị bỏ qua).
/// - Chỉ xét chủ đề có tổng totalReviews ≥ [StatisticsConstants.minTotalReviewsForAccuracy].
/// - Kết quả sắp xếp ổn định theo topicId (dễ hiển thị, tái lập).
abstract final class TopicAccuracyEngine {
  TopicAccuracyEngine._();

  static List<TopicAccuracy> accuracyByTopic({
    required List<WordProgress> progress,
    required Set<String> activeTopicIds,
  }) {
    final totals = <String, _TopicTotals>{};
    for (final p in progress) {
      if (!activeTopicIds.contains(p.topicId)) continue;
      final acc = totals.putIfAbsent(p.topicId, _TopicTotals.new);
      acc.totalReviews += p.totalReviews;
      acc.correctReviews += p.correctReviews;
    }

    final result = <TopicAccuracy>[];
    for (final entry in totals.entries) {
      final acc = entry.value;
      if (acc.totalReviews < StatisticsConstants.minTotalReviewsForAccuracy) {
        continue;
      }
      result.add(
        TopicAccuracy(
          topicId: entry.key,
          correctRate: acc.correctReviews / acc.totalReviews,
          totalReviews: acc.totalReviews,
        ),
      );
    }

    result.sort((a, b) => a.topicId.compareTo(b.topicId));
    return result;
  }
}

class _TopicTotals {
  int totalReviews = 0;
  int correctReviews = 0;
}
