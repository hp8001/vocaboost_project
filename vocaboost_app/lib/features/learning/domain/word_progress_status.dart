import '../../../core/constants/learning_constants.dart';
import 'word_progress.dart';

/// Trạng thái HIỂN THỊ của một từ trên màn danh sách từ (L13).
///
/// Đây là phân loại dành cho UI, KHÔNG phải state FSRS lưu trong Firestore
/// (state `new` không bao giờ được lưu — từ chưa học = chưa có tài liệu
/// `word_progress`):
/// - Mới: chưa có tài liệu tiến độ.
/// - Đang học: state `learning` hoặc `relearning`.
/// - Ôn lại: state `review` nhưng chưa đủ điều kiện thuần thục.
/// - Thuần thục: state `review` VÀ stability ≥ [LearningConstants.masteredStabilityDays]
///   VÀ totalReviews ≥ [LearningConstants.masteredMinReviews].
enum WordProgressStatus { newWord, learning, review, mastered }

extension WordProgressStatusX on WordProgressStatus {
  /// Nhãn tiếng Việt hiển thị trên chip.
  String get label => switch (this) {
        WordProgressStatus.newWord => 'Mới',
        WordProgressStatus.learning => 'Đang học',
        WordProgressStatus.review => 'Ôn lại',
        WordProgressStatus.mastered => 'Thuần thục',
      };
}

/// Phân loại [WordProgressStatus] cho một từ từ bản ghi tiến độ
/// (null = chưa học → Mới). Thuần Dart — có unit test.
abstract final class WordProgressClassifier {
  WordProgressClassifier._();

  static WordProgressStatus classify(WordProgress? progress) {
    if (progress == null) return WordProgressStatus.newWord;
    return switch (progress.state) {
      'learning' || 'relearning' => WordProgressStatus.learning,
      'review' => progress.stability >= LearningConstants.masteredStabilityDays &&
              progress.totalReviews >= LearningConstants.masteredMinReviews
          ? WordProgressStatus.mastered
          : WordProgressStatus.review,
      // state lạ/không hợp lệ: coi như chưa học (phòng thủ, không crash).
      _ => WordProgressStatus.newWord,
    };
  }
}

/// Trả về `true` nếu [progress] đã đến hạn ôn tập tại thời điểm [now]:
/// từ ĐÃ có tiến độ VÀ `nextReviewDate ≤ now` — cùng ngữ nghĩa với `fetchDue`
/// (isLessThanOrEqualTo) và `homeOverviewProvider` (!nextReviewDate.isAfter(now)).
/// [now] nên là UTC (caller chuẩn hóa qua `nowProvider`); hàm tự `toUtc()` phòng thủ.
bool isDue(WordProgress? progress, DateTime now) {
  if (progress == null) return false;
  return !progress.nextReviewDate.isAfter(now.toUtc());
}
