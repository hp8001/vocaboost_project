// Tiện ích ngày giờ theo giờ Việt Nam (UTC+7).
//
// Lưu ý: mọi DateTime trong Firestore được lưu chuẩn UTC; hàm này trả về
// kết quả dưới dạng UTC để ghi thẳng vào Firestore.

/// Trả về thời điểm 00:00 thứ Hai KẾ TIẾP theo giờ Việt Nam (UTC+7),
/// dưới dạng [DateTime] UTC. Kết quả luôn nằm trong tương lai.
DateTime nextMondayStartUtc(DateTime now) {
  final utc = now.toUtc();
  // Chuyển sang giờ VN để tính ngày trong tuần.
  final vn = utc.add(const Duration(hours: 7));
  // dart:core DateTime.weekday: thứ Hai = 1 ... Chủ nhật = 7.
  final daysUntilNextMonday = (DateTime.monday - vn.weekday) % 7;
  final nextMondayLocal = DateTime.utc(vn.year, vn.month, vn.day).add(
    Duration(days: daysUntilNextMonday == 0 ? 7 : daysUntilNextMonday),
  );
  return nextMondayLocal.subtract(const Duration(hours: 7));
}
/// Định dạng ngày theo giờ Việt Nam (UTC+7): dd/MM/yyyy.
/// Luôn chuẩn hóa về UTC trước khi cộng 7 giờ (không phụ thuộc đầu vào).
String formatVietnamDate(DateTime dateTime) {
  final vn = dateTime.toUtc().add(const Duration(hours: 7));
  final day = vn.day.toString().padLeft(2, '0');
  final month = vn.month.toString().padLeft(2, '0');
  return '$day/$month/${vn.year}';
}

/// Trả về thời điểm 00:00 theo giờ Việt Nam (UTC+7) của NGÀY LỊCH chứa
/// [dateTime], dưới dạng [DateTime] UTC (chỉ giữ ngày/tháng/năm).
/// Ví dụ: 2026-11-27 16:59:59Z (= 23:59:59 VN) → 2026-11-26 17:00Z
/// và 2026-11-27 17:00:00Z (= 00:00:00 VN ngày 28) → 2026-11-27 17:00Z.
DateTime startOfVietnamDayUtc(DateTime dateTime) {
  final vn = dateTime.toUtc().add(const Duration(hours: 7));
  return DateTime.utc(vn.year, vn.month, vn.day)
      .subtract(const Duration(hours: 7));
}

/// Số ngày lịch chênh nhau giữa hai mốc thời gian theo giờ Việt Nam (UTC+7).
/// Kết quả = dayIndex(a) − dayIndex(b); âm nếu `a` trước `b`.
int vietnamDayDifference(DateTime a, DateTime b) =>
    startOfVietnamDayUtc(a).difference(startOfVietnamDayUtc(b)).inDays;

/// Trả về thời điểm 00:00 thứ Hai của TUẦN chứa [now] theo giờ Việt Nam
/// (UTC+7), dưới dạng [DateTime] UTC.
///
/// Tuần bắt đầu thứ Hai 00:00 theo UTC+7 (trùng quy ước reset của bảng xếp
/// hạng — xem plan v33 > xp_gamification.leaderboard.reset).
DateTime startOfVietnamWeekUtc(DateTime now) {
  final utc = now.toUtc();
  // Chuyển sang giờ VN để tính ngày trong tuần.
  final vn = utc.add(const Duration(hours: 7));
  // dart:core DateTime.weekday: thứ Hai = 1 ... Chủ nhật = 7.
  final daysSinceMonday = (vn.weekday - DateTime.monday) % 7;
  final mondayLocal = DateTime.utc(vn.year, vn.month, vn.day)
      .subtract(Duration(days: daysSinceMonday));
  return mondayLocal.subtract(const Duration(hours: 7));
}

/// Nhãn tuần dạng "Tuần dd/MM – dd/MM" (thứ Hai → Chủ nhật theo UTC+7) cho
/// [now]. Tự ghép chuỗi, không phụ thuộc khởi tạo locale.
String formatVietnamWeekLabel(DateTime now) {
  final startUtc = startOfVietnamWeekUtc(now);
  final sundayUtc = startUtc.add(const Duration(days: 6));
  final startVn = startUtc.add(const Duration(hours: 7));
  final sundayVn = sundayUtc.add(const Duration(hours: 7));
  String two(int n) => n.toString().padLeft(2, '0');
  return 'Tuần ${two(startVn.day)}/${two(startVn.month)} – '
      '${two(sundayVn.day)}/${two(sundayVn.month)}';
}

