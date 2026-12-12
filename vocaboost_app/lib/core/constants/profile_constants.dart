/// Cấu hình màn Hồ sơ (P11-1): tên hiển thị, mục tiêu ngày, avatar.
///
/// Nguồn sự thật: docs/master_plan_v33.json > firestore_schema.collections.users
/// và screens[profile] + quyết định user P11-1 (avatar chữ cái đầu, màu cố
/// định theo uid; không ảnh, không Firebase Storage, không ghi photoUrl).
abstract final class ProfileConstants {
  ProfileConstants._();

  /// Độ dài tối thiểu của tên hiển thị (đếm theo rune).
  static const int displayNameMinLength = 2;

  /// Độ dài tối đa của tên hiển thị (đếm theo rune).
  static const int displayNameMaxLength = 30;

  /// Mục tiêu từ mới mỗi ngày tối thiểu.
  static const int dailyGoalMin = 5;

  /// Mục tiêu từ mới mỗi ngày tối đa.
  static const int dailyGoalMax = 30;

  /// Bước nhảy của thanh trượt mục tiêu ngày.
  static const int dailyGoalStep = 5;

  /// Số màu trong bảng màu avatar (chỉ số màu = băm uid % size).
  static const int avatarPaletteSize = 6;

  /// Ký tự thay thế khi tên rỗng / toàn khoảng trắng.
  static const String avatarFallbackCharacter = '?';

  /// Bán kính avatar nhỏ dùng cho thanh trên Home (đường kính 32).
  static const double avatarSmallRadius = 16;

  /// Thời gian chờ ghi hồ sơ trước khi trả savedPendingSync.
  static const Duration profileSaveTimeout = Duration(seconds: 5);
}
