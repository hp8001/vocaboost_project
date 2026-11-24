/// Chuẩn hóa chuỗi để phục vụ so sánh khi chấm điểm (P7b-2a / P9).
///
/// Đúng theo plan v33 > stt_normalization.normalize_function:
/// 1. toLowerCase + trim
/// 2. Bỏ ký tự KHÔNG phải `\w` hoặc `\s` (dấu câu, ký tự đặc biệt…)
/// 3. Gộp nhiều khoảng trắng thành 1.
///
/// LƯU Ý QUAN TRỌNG: `\w` của Dart CHỈ khớp ký tự ASCII
/// (`[A-Za-z0-9_]`) — chữ có dấu (vd "mẹ") sẽ bị bỏ phần có dấu
/// (→ "m"). Vì vậy MỌI kiểm tra ngôn ngữ phải chạy trên chuỗi GỐC
/// TRƯỚC khi chuẩn hóa.
String normalizeForScoring(String text) {
  return text
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'[^\w\s]'), '')
      .replaceAll(RegExp(r'\s+'), ' ');
}
