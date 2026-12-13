import 'vocabulary.dart';

/// Lọc danh sách từ vựng chỉ giữ lại từ thỏa CẢ HAI:
/// - `isActive == true` (chính bản thân từ đang hoạt động), và
/// - chủ đề của từ (`topicId`) nằm trong tập [activeTopicIds] — tập id các
///   chủ đề đang hiển thị cho học viên (topics có `isActive == true`).
///
/// Dùng chung cho MỌI tính năng học viên (Ôn tập, Quiz, Phát âm, Home,
/// Thống kê, Từ yếu...) để hành vi nhất quán: từ thuộc chủ đề đã bị admin ẩn
/// sẽ không xuất hiện ở bất kỳ đâu.
List<Vocabulary> visibleVocabularies({
  required List<Vocabulary> activeVocabs,
  required Set<String> activeTopicIds,
}) {
  return activeVocabs
      .where((v) => v.isActive && activeTopicIds.contains(v.topicId))
      .toList();
}
