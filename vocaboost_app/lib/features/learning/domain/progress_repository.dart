import 'word_progress.dart';

/// Giao diện tầng dữ liệu Tiến độ từ vựng (P7a).
///
/// Domain thuần Dart — cài đặt thật (Firestore) nằm ở tầng data.
/// `uid` luôn được truyền từ lớp gọi (KHÔNG đọc FirebaseAuth ở lớp data).
abstract interface class ProgressRepository {
  /// Lấy toàn bộ tiến độ của [uid] trong chủ đề [topicId].
  ///
  /// Bản ghi có `state` lạ / không phân tích được sẽ bị bỏ qua (không crash).
  /// Tiến độ rỗng là hợp lệ — KHÔNG dùng ensureAvailable.
  Future<Map<String, WordProgress>> fetchByTopic({
    required String uid,
    required String topicId,
  });

  /// Lấy danh sách tiến độ đến hạn ôn tập của [uid] tại thời điểm [now]
  /// (nextReviewDate ≤ now), sắp xếp theo nextReviewDate tăng dần.
  /// State lạ / malformed bị bỏ qua (không crash).
  Future<List<WordProgress>> fetchDue({
    required String uid,
    required DateTime now,
  });

  /// Lấy TOÀN BỘ tiến độ của [uid] (không lọc theo topicId) — dùng cho lưới
  /// chủ đề L03. State lạ / malformed bị bỏ qua (không crash).
  /// Tiến độ rỗng là hợp lệ — KHÔNG dùng ensureAvailable.
  Future<List<WordProgress>> fetchAll({required String uid});

  /// Lưu (upsert) một [WordProgress] của [uid] tại users/{uid}/word_progress/{wordId}.
  Future<void> save({required String uid, required WordProgress progress});

  /// Lưu điểm phát âm tốt nhất + độ tin cậy của lượt chấm gần nhất cho một từ
  /// (users/{uid}/word_progress/{wordId}). Chỉ cập nhật HAI trường liên quan —
  /// tuyệt đối không đụng các trường FSRS (stability/difficulty/...).
  /// [confidence] null → không ghi/đè lastPronunciationConfidence.
  Future<void> savePronunciation({
    required String uid,
    required String wordId,
    required double bestScore,
    required double? confidence,
  });
}
