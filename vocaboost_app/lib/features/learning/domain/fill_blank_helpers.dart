// Helper thuần Dart cho màn hình Điền từ (L15) — P7b-2a.

/// Kết quả gợi ý điền từ.
typedef FillBlankHint = ({String hint, int letterCount});

bool _isAsciiLetter(String ch) {
  final c = ch.codeUnitAt(0);
  return (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
}

/// Dựng gợi ý cho một từ/cụm từ: giữ chữ cái đầu của MỖI token
/// (tách bởi khoảng trắng/gạch nối/dấu nháy), các chữ cái còn lại thay
/// bằng '_'. Khoảng trắng/gạch nối/dấu nháy gốc được GIỮ NGUYÊN.
///
/// Ví dụ:
/// - "mother" → "m _ _ _ _ _", letterCount = 6
/// - "ice cream" → "i _ _ c _ _ _ _" (một dấu cách giữa 2 token),
///   letterCount = 8
/// - "well-being" → "w _ _ _ - b _ _ _ _", letterCount = 9
/// - "don't" → "d _ _ ' t", letterCount = 4
///
/// letterCount đếm SỐ CHỮ CÁI (không tính khoảng trắng/gạch nối/dấu nháy).
FillBlankHint buildFillBlankHint(String word) {
  final buffer = StringBuffer();
  var letterCount = 0;
  var atWordStart = true;
  for (final ch in word.split('')) {
    if (_isAsciiLetter(ch)) {
      if (buffer.isNotEmpty && !buffer.toString().endsWith(' ')) {
        buffer.write(' ');
      }
      buffer.write(atWordStart ? ch : '_');
      letterCount++;
      atWordStart = false;
    } else {
      // Giữ nguyên separator; chỉ thêm khoảng trắng bao quanh khi không phải
      // khoảng trắng (tránh kép space "i _ _   c …").
      if (ch != ' ') {
        if (buffer.isNotEmpty && !buffer.toString().endsWith(' ')) {
          buffer.write(' ');
        }
        buffer.write(ch);
      } else if (buffer.isNotEmpty && !buffer.toString().endsWith(' ')) {
        buffer.write(' ');
      }
      atWordStart = true;
    }
  }
  return (hint: buffer.toString(), letterCount: letterCount);
}

/// Tạo câu có chỗ trống: thay MỌI lần từ đích xuất hiện trong [exampleEn]
/// (khớp nguyên từ, không phân biệt hoa/thường) bằng "______".
///
/// Trả về null khi không tìm thấy từ nào (vd biến thể "families" so với
/// "family") hoặc [exampleEn] rỗng — UI sẽ ẨN dòng câu, không crash.
///
/// LƯU Ý: phải dùng `r'\b'` (raw string) — `'\b'` trong Dart là ký tự
/// backspace, KHÔNG phải word boundary của regex.
String? buildSentenceWithBlank(String exampleEn, String word) {
  if (exampleEn.trim().isEmpty || word.isEmpty) return null;
  final pattern = RegExp(
    r'\b' + RegExp.escape(word) + r'\b',
    caseSensitive: false,
  );
  final result = exampleEn.replaceAll(pattern, '______');
  return result == exampleEn ? null : result;
}
