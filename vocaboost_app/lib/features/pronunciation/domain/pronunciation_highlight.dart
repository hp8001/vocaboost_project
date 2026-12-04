/// Đánh dấu khác biệt giữa chuỗi STT và từ đích (thuần Dart) để hiển thị
/// phản hồi luyện phát âm (plan v33 > pronunciation_flow.step10).
///
/// Hai chuỗi đầu vào PHẢI đã chuẩn hóa bằng normalizeForScoring trước khi gọi.
library;

/// Loại khác biệt giữa chuỗi STT (đã chuẩn hóa) và từ đích.
enum CharHighlightKind {
  /// Ký tự khớp giữa STT và đích.
  match,

  /// Ký tự đích bị nghe thành ký tự khác (thay thế).
  substitute,

  /// Ký tự có ở từ đích nhưng STT thiếu.
  missing,

  /// Ký tự STT thừa so với từ đích.
  extra,
}

/// Một phần tử highlight trong phản hồi phát âm.
///
/// [char] là ký tự được đánh dấu, LẤY TỪ:
/// - [CharHighlightKind.match] / [CharHighlightKind.substitute] /
///   [CharHighlightKind.missing]: LẤY TỪ TỪ ĐÍCH (normalizedTarget) — vì các
///   phần tử này ánh xạ tới một ký tự của từ đích.
/// - [CharHighlightKind.extra]: LẤY TỪ CHUỖI STT (normalizedStt) — vì đây là
///   ký tự STT phát âm thừa, không có chỗ tương ứng trong từ đích.
class CharHighlight {
  const CharHighlight({required this.char, required this.kind});

  final String char;
  final CharHighlightKind kind;

  @override
  bool operator ==(Object other) =>
      other is CharHighlight && other.char == char && other.kind == kind;

  @override
  int get hashCode => Object.hash(char, kind);

  @override
  String toString() => 'CharHighlight(char: $char, kind: ${kind.name})';
}

/// So sánh [normalizedStt] với [normalizedTarget] và trả danh sách
/// [CharHighlight] theo thứ tự trái → phải.
///
/// Thuật toán: dựng bảng DP Levenshtein đầy đủ rồi truy vết ngược từ
/// (n, m) về (0, 0); sau đó đảo danh sách về thứ tự ban đầu.
///
/// Quy tắc chọn đường khi nhiều phương án cùng chi phí (ưu tiên CỐ ĐỊNH):
/// 1. Chéo (match/substitute)
/// 2. Missing (ký tự có ở từ đích, STT thiếu)
/// 3. Extra (STT thừa)
/// Kết quả xác định cho cùng một cặp đầu vào.
List<CharHighlight> highlightPronunciationDifferences(
  String normalizedStt,
  String normalizedTarget,
) {
  final n = normalizedStt.length;
  final m = normalizedTarget.length;

  // Bảng DP Levenshtein đầy đủ (n+1)×(m+1).
  final dp = List<List<int>>.generate(
    n + 1,
    (i) => List<int>.filled(m + 1, 0),
  );
  for (var i = 0; i <= n; i++) {
    dp[i][0] = i;
  }
  for (var j = 0; j <= m; j++) {
    dp[0][j] = j;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final cost = normalizedStt.codeUnitAt(i - 1) ==
              normalizedTarget.codeUnitAt(j - 1)
          ? 0
          : 1;
      dp[i][j] = [
        dp[i - 1][j] + 1, // extra (STT thừa)
        dp[i][j - 1] + 1, // missing (thiếu ký tự đích)
        dp[i - 1][j - 1] + cost, // match / substitute
      ].reduce((x, y) => x < y ? x : y);
    }
  }

  // Truy vết ngược từ (n, m) về (0, 0); ưu tiên chéo → missing → extra.
  final highlights = <CharHighlight>[];
  var i = n;
  var j = m;
  while (i > 0 || j > 0) {
    if (i > 0 && j > 0) {
      final cost = normalizedStt.codeUnitAt(i - 1) ==
              normalizedTarget.codeUnitAt(j - 1)
          ? 0
          : 1;
      if (dp[i][j] == dp[i - 1][j - 1] + cost) {
        highlights.add(
          CharHighlight(
            char: normalizedTarget[j - 1],
            kind: cost == 0
                ? CharHighlightKind.match
                : CharHighlightKind.substitute,
          ),
        );
        i--;
        j--;
        continue;
      }
    }
    // Missing: tiêu thụ ký tự đích b[j-1] (STT thiếu).
    if (j > 0 && dp[i][j] == dp[i][j - 1] + 1) {
      highlights.add(
        CharHighlight(char: normalizedTarget[j - 1], kind: CharHighlightKind.missing),
      );
      j--;
      continue;
    }
    // Extra: tiêu thụ ký tự STT a[i-1] (STT thừa).
    if (i > 0 && dp[i][j] == dp[i - 1][j] + 1) {
      highlights.add(
        CharHighlight(char: normalizedStt[i - 1], kind: CharHighlightKind.extra),
      );
      i--;
      continue;
    }
    // An toàn: không thể xảy ra nếu DP đúng; dừng để tránh vô hạn.
    break;
  }

  return highlights.reversed.toList();
}
