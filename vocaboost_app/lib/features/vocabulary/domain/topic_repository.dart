import 'topic.dart';

/// Giao diện tầng dữ liệu Chủ đề từ vựng (P5 — chỉ đọc).
///
/// Domain thuần Dart — cài đặt thật (Firestore) nằm ở tầng data.
abstract interface class TopicRepository {
  /// Lấy danh sách chủ đề đang hoạt động (`isActive == true`).
  ///
  /// Learner LUÔN truy vấn kèm `where('isActive', isEqualTo: true)` vì
  /// quy tắc bảo mật Firestore không tự lọc dữ liệu.
  Future<List<Topic>> fetchActiveTopics();

  /// Đọc 1 chủ đề theo id; null nếu không tồn tại / không hoạt động.
  Future<Topic?> fetchTopicById(String id);
}
