/// Cấu hình phân hệ Quản trị (P12-1).
///
/// Mọi số giới hạn / thời gian của màn admin phải nằm ở đây
/// (quy tắc dự án: không rải số magic trong code).
abstract final class AdminConstants {
  AdminConstants._();

  /// Giới hạn số tài khoản đọc một lần (danh sách Người dùng).
  static const int userListLimit = 200;

  /// Thời gian chờ tối đa cho thao tác ghi của phân hệ Quản trị.
  static const Duration writeTimeout = Duration(seconds: 8);

  // ── Chủ đề (P12-2a) ───────────────────────────────────────────

  /// Độ dài tối đa của mã chủ đề (slug sinh từ tên tiếng Anh).
  static const int topicSlugMaxLength = 40;

  /// Thứ tự hiển thị tối thiểu của chủ đề.
  static const int topicMinOrder = 1;

  /// Độ dài tối đa của tên chủ đề (tiếng Việt / tiếng Anh).
  static const int topicNameMaxLength = 60;

  /// Danh sách emoji cố định để chọn biểu tượng chủ đề
  /// (hộp thoại lưới ~24 emoji hợp chủ đề từ vựng).
  static const List<String> topicEmojis = [
    '👨‍👩‍👧‍👦',
    '👪',
    '🍔',
    '🍕',
    '☕',
    '🍜',
    '✈️',
    '🗺️',
    '🏖️',
    '💼',
    '🏢',
    '💻',
    '📱',
    '🏥',
    '🩺',
    '🎓',
    '📚',
    '🌿',
    '🌳',
    '⚽',
    '🛒',
    '🏠',
    '😊',
    '⏰',
  ];

  // ── Từ vựng (P12-2b) ─────────────────────────────────────────

  /// Độ dài tối đa của từ tiếng Anh.
  static const int vocabWordMaxLength = 50;

  /// Độ dài tối đa của nghĩa tiếng Việt.
  static const int vocabMeaningMaxLength = 100;

  /// Độ dài tối đa của phiên âm IPA.
  static const int vocabIpaMaxLength = 50;

  /// Độ dài tối đa của mỗi ví dụ (tiếng Anh / tiếng Việt).
  static const int vocabExampleMaxLength = 200;
}

