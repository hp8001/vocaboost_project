import 'offline_data_policy.dart';
import 'topic.dart';

/// Giao diện tầng dữ liệu Chủ đề từ vựng (P5 — chỉ đọc).
///
/// Domain thuần Dart — cài đặt thật (Firestore) nằm ở tầng data.
abstract interface class TopicRepository {
  /// Lấy danh sách chủ đề đang hoạt động (`isActive == true`).
  ///
  /// Learner LUÔN truy vấn kèm `where('isActive', isEqualTo: true)` vì
  /// quy tắc bảo mật Firestore không tự lọc dữ liệu.
  ///
  /// Ném [OfflineDataUnavailableException] khi kết quả rỗng đến từ cache
  /// cục bộ (offline, chưa có dữ liệu).
  Future<List<Topic>> fetchActiveTopics();

  /// Đọc 1 chủ đề theo id; null nếu không tồn tại / không hoạt động.
  ///
  /// Ném [OfflineDataUnavailableException] khi document không tồn tại trong
  /// cache cục bộ (offline) hoặc Firebase báo lỗi unavailable.
  Future<Topic?> fetchTopicById(String id);

  /// Tải sẵn danh sách chủ đề hoạt động từ server (Source.server) vào cache
  /// cục bộ. Best-effort: lỗi/offline/timeout do lớp gọi xử lý
  /// (xem `PrefetchCoordinator`).
  Future<void> prefetchActiveTopics();
}
