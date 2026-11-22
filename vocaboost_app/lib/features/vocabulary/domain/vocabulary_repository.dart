import 'offline_data_policy.dart';
import 'vocabulary.dart';

/// Giao diện tầng dữ liệu Từ vựng (P5 — chỉ đọc).
///
/// Domain thuần Dart — cài đặt thật (Firestore) nằm ở tầng data.
abstract interface class VocabularyRepository {
  /// Lấy danh sách từ đang hoạt động của một chủ đề
  /// (`topicId` khớp và `isActive == true`).
  ///
  /// Ném [OfflineDataUnavailableException] khi kết quả rỗng đến từ cache
  /// cục bộ (offline, chưa có dữ liệu).
  Future<List<Vocabulary>> fetchActiveByTopic(String topicId);

  /// Đọc 1 từ theo id; null nếu không tồn tại / không hoạt động.
  ///
  /// Ném [OfflineDataUnavailableException] khi document không tồn tại trong
  /// cache cục bộ (offline) hoặc Firebase báo lỗi unavailable.
  Future<Vocabulary?> fetchVocabularyById(String id);

  /// Lấy toàn bộ từ đang hoạt động (isActive == true) để ôn tập (L05).
  /// Ném [OfflineDataUnavailableException] khi kết quả rỗng từ cache cục bộ.
  Future<List<Vocabulary>> fetchAllActive();

  /// Tải sẵn toàn bộ từ đang hoạt động từ server (Source.server) vào cache
  /// cục bộ. Best-effort: lỗi/offline/timeout do lớp gọi xử lý
  /// (xem `PrefetchCoordinator`).
  Future<void> prefetchActiveVocabularies();
}
