/// Tiến độ mục tiêu ngày cho thẻ Home "Mục tiêu hôm nay" (P10-3b).
///
/// Thuần Dart, chỉ nhận số liệu đã có; KHÔNG sửa `DailyGoalCalculator`
/// (thưởng +20 XP giữ nguyên).
class DailyGoalProgress {
  const DailyGoalProgress({required this.fraction, required this.achieved});

  /// Tỷ lệ hoàn thành, kẹp trong [0, 1].
  final double fraction;

  /// Đúng khi `learnedToday >= dailyGoal`.
  final bool achieved;

  /// Tính tiến độ từ số từ đã học hôm nay và mục tiêu.
  ///
  /// Trả về `null` khi mục tiêu không hợp lệ (`dailyGoal <= 0`) — UI sẽ ẩn
  /// thẻ. Khi `dailyGoal > 0`, `fraction` luôn được kẹp trong [0, 1] nên
  /// vượt mục tiêu (vd 12/10) vẫn hiển thị đầy thanh.
  static DailyGoalProgress? of({
    required int learnedToday,
    required int dailyGoal,
  }) {
    if (dailyGoal <= 0) return null;
    final fraction = (learnedToday / dailyGoal).clamp(0.0, 1.0);
    return DailyGoalProgress(
      fraction: fraction,
      achieved: learnedToday >= dailyGoal,
    );
  }
}
