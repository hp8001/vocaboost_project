import '../../vocabulary/domain/topic.dart';

/// Giao diện tầng dữ liệu Quản trị — chủ đề (A04).
///
/// Domain thuần Dart — cài đặt thật (Firestore) nằm ở tầng data.
abstract interface class AdminTopicRepository {
  /// Đọc TẤT CẢ chủ đề (kể cả ẩn), sắp theo `order` tăng dần.
  Future<List<Topic>> fetchTopics();

  /// Đọc một chủ đề theo id; null nếu không tồn tại.
  Future<Topic?> fetchTopicById(String topicId);

  /// Tạo chủ đề mới với doc id = slug. Nếu slug đã tồn tại thì ném
  /// [TopicSlugExistsException] và không ghi đè.
  Future<void> createTopic(Topic topic);

  /// Sửa chủ đề: chỉ đổi nameVi/nameEn/icon/order/isActive
  /// (không đổi id/totalWords).
  Future<void> updateTopic(Topic topic);

  /// Ẩn/hiện chủ đề: chỉ đổi đúng một trường isActive.
  Future<void> setActive({required String topicId, required bool active});
}

/// Slug chủ đề đã tồn tại khi tạo (không ghi đè).
class TopicSlugExistsException implements Exception {
  const TopicSlugExistsException(this.slug);

  final String slug;

  @override
  String toString() => 'TopicSlugExistsException($slug)';
}

/// Không tìm thấy chủ đề theo id (hợp đồng repository; fetchTopicById trả về
/// null thay vì ném exception để màn sửa hiển thị trạng thái rỗng).
class TopicNotFoundException implements Exception {
  const TopicNotFoundException(this.topicId);

  final String topicId;

  @override
  String toString() => 'TopicNotFoundException($topicId)';
}
