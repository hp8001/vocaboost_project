/// Ghi dữ liệu hồ sơ người dùng — interface domain thuần.
abstract interface class ProfileRepository {
  /// Cập nhật tên hiển thị. Chỉ ghi đúng một trường `displayName`.
  Future<void> updateDisplayName(String uid, String name);

  /// Cập nhật mục tiêu ngày. Chỉ ghi đúng một trường `dailyGoal`.
  Future<void> updateDailyGoal(String uid, int goal);
}
