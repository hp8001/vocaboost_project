/// Số liệu tổng quan cho AdminHome (A01).
class AdminOverview {
  const AdminOverview({
    required this.totalUsers,
    required this.totalVocabularies,
    required this.activeToday,
  });

  /// Tổng số tài khoản.
  final int totalUsers;

  /// Tổng số từ vựng (TẤT CẢ, kể cả đang ẩn).
  final int totalVocabularies;

  /// Số người dùng học hôm nay (lastStudyDate ≥ đầu ngày UTC+7).
  final int activeToday;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AdminOverview &&
            totalUsers == other.totalUsers &&
            totalVocabularies == other.totalVocabularies &&
            activeToday == other.activeToday;
  }

  @override
  int get hashCode => Object.hash(totalUsers, totalVocabularies, activeToday);

  @override
  String toString() =>
      'AdminOverview(totalUsers: $totalUsers, totalVocabularies: $totalVocabularies, activeToday: $activeToday)';
}

/// Giao diện tầng dữ liệu Quản trị — thống kê dashboard.
abstract interface class AdminStatsRepository {
  Future<AdminOverview> fetchOverview({required DateTime now});
}
