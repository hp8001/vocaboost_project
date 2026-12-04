/// Levenshtein Distance — khoảng cách sửa đổi tối thiểu giữa hai chuỗi.
///
/// Dùng trong luồng chấm điểm phát âm (plan v33 > stt_normalization.scoring_formula,
/// pronunciation_flow.step7). Thuần Dart, không import Flutter/Firebase.
library;

/// Tính khoảng cách Levenshtein giữa [a] và [b].
///
/// Số phép toán tối thiểu (chèn, xóa, thay) để biến [a] thành [b].
/// Quy hoạch động chỉ giữ HAI hàng: độ phức tạp thời gian O(m×n),
/// bộ nhớ O(n) với n = độ dài [b].
int levenshteinDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  var prev = List<int>.generate(b.length + 1, (j) => j);

  for (var i = 1; i <= a.length; i++) {
    final curr = List<int>.filled(b.length + 1, 0);
    curr[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      curr[j] = [
        curr[j - 1] + 1, // chèn ký tự b[j-1] (missing)
        prev[j] + 1, // xóa ký tự a[i-1] (extra)
        prev[j - 1] + cost, // khớp / thay thế
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = curr;
  }

  return prev.last;
}
