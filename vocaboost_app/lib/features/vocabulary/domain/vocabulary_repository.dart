import 'vocabulary.dart';

/// Giao diện tầng dữ liệu Từ vựng (P5 — chỉ đọc).
///
/// Domain thuần Dart — cài đặt thật (Firestore) nằm ở tầng data.
abstract interface class VocabularyRepository {
  /// Lấy danh sách từ đang hoạt động của một chủ đề
  /// (`topicId` khớp và `isActive == true`).
  Future<List<Vocabulary>> fetchActiveByTopic(String topicId);

  /// Đọc 1 từ theo id; null nếu không tồn tại / không hoạt động.
  Future<Vocabulary?> fetchVocabularyById(String id);
}
