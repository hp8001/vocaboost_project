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
