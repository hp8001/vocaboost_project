import '../../vocabulary/domain/vocabulary.dart';
import 'admin_topic_repository.dart' show TopicNotFoundException;

/// Giao diện tầng dữ liệu Quản trị — từ vựng (A03).
///
/// Domain thuần Dart — mọi ghi dùng runTransaction đọc-trước-ghi-sau.
abstract interface class AdminVocabRepository {
  /// Đọc toàn bộ từ của một chủ đề (kể cả ẩn), chưa sắp xếp.
  Future<List<Vocabulary>> fetchByTopic(String topicId);

  /// Đọc một từ theo id; null nếu không tồn tại.
  Future<Vocabulary?> fetchById(String wordId);

  /// Tạo từ mới: đọc chủ đề trước; thiếu → [TopicNotFoundException]
  /// (không ghi gì). Nếu từ isActive → totalWords +1.
  Future<void> createVocabulary({
    required String word,
    required String meaning,
    required String ipa,
    required String exampleEn,
    required String exampleVi,
    required String topicId,
    required String partOfSpeech,
    required String cefrLevel,
    required bool isActive,
  });

  /// Sửa từ: đọc từ trước; thiếu → [VocabularyNotFoundException].
  /// Chỉ update 8 trường (không id/topicId). Đổi isActive → ±1 totalWords;
  /// chủ đề thiếu khi cần cập nhật → [TopicNotFoundException], không ghi.
  Future<void> updateVocabulary(Vocabulary vocabulary);

  /// Ẩn/hiện từ: cùng cơ chế như updateVocabulary (±1).
  Future<void> setActive({required String wordId, required bool active});

  /// Xóa từ: xóa doc; nếu từ đang active và chủ đề còn tồn tại → totalWords −1;
  /// chủ đề mất → vẫn xóa từ. Từ thiếu → [VocabularyNotFoundException].
  Future<void> deleteVocabulary(String wordId);
}

/// Không tìm thấy từ vựng theo id.
class VocabularyNotFoundException implements Exception {
  const VocabularyNotFoundException(this.wordId);

  final String wordId;

  @override
  String toString() => 'VocabularyNotFoundException($wordId)';
}
