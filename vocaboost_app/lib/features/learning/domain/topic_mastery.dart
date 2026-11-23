import '../../vocabulary/domain/vocabulary.dart';
import 'word_progress.dart';
import 'word_progress_status.dart';

/// Tính toán mức độ hoàn thành (%) theo chủ đề cho lưới L03 (/topics).
///
/// Thuần Dart — không import Flutter/Firebase, có unit test.
abstract final class TopicMastery {
  TopicMastery._();

  /// Đếm số từ THUẦN THỤC theo chủ đề.
  ///
  /// - Chỉ đếm từ nằm trong danh sách từ ACTIVE ([activeVocabularies]);
  ///   bản ghi tiến độ mồ côi (từ ẩn/xóa) tự bị loại.
  /// - Khóa map là vocabulary.topicId (chủ đề của từ lấy từ từ vựng active).
  /// - Từ active chưa có tiến độ không được tính.
  static Map<String, int> countMasteredByTopic({
    required List<WordProgress> progress,
    required List<Vocabulary> activeVocabularies,
  }) {
    final progressById = {for (final p in progress) p.wordId: p};
    final result = <String, int>{};
    for (final v in activeVocabularies) {
      final p = progressById[v.id];
      if (p == null) continue;
      if (WordProgressClassifier.classify(p) != WordProgressStatus.mastered) {
        continue;
      }
      result[v.topicId] = (result[v.topicId] ?? 0) + 1;
    }
    return result;
  }

  /// Phần trăm hoàn thành: mastered / total × 100, làm tròn, giới hạn 0–100.
  static int masteryPercent({required int mastered, required int total}) {
    if (total <= 0) return 0;
    final rounded = (mastered * 100 / total).round();
    return rounded < 0 ? 0 : (rounded > 100 ? 100 : rounded);
  }
}
