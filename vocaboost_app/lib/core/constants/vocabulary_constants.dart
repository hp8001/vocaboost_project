/// Hằng số cấu hình tính năng Từ vựng (P17b — cache fetchAllActive).
abstract final class VocabularyCacheConstants {
  VocabularyCacheConstants._();

  /// TTL cho `fetchAllActive()` của [CachingVocabularyRepository] (cache bộ nhớ).
  ///
  /// Hệ quả: học viên thấy thay đổi ẩn/hiện/thêm từ của admin chậm tối đa
  /// khoảng thời gian này, hoặc sau khi mở lại app / đổi tài khoản.
  static const Duration fetchAllActiveTtl = Duration(minutes: 5);
}
