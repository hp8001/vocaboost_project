import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P14a-2 — mọi IconButton user-facing (gồm .filled/.filledTonal/.outlined)
/// trong lib/ (trừ core/dev/) phải khai báo tooltip. Đếm ngoặc để lấy đúng
/// thân widget nhiều dòng thay vì cửa sổ ký tự cố định.
void main() {
  test('P14a-2 — không còn IconButton thiếu tooltip ở phần user-facing', () {
    final offenders = <String>[];
    final pattern =
        RegExp(r'\bIconButton(\.filled|\.filledTonal|\.outlined)?\s*\(');

    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      if (file.path.replaceAll(r'\', '/').contains('/core/dev/')) continue;

      final source = file.readAsStringSync();
      for (final match in pattern.allMatches(source)) {
        var depth = 0;
        var end = match.end - 1; // vị trí '('
        for (var i = match.end - 1; i < source.length; i++) {
          final ch = source[i];
          if (ch == '(') depth++;
          if (ch == ')') {
            depth--;
            if (depth == 0) {
              end = i;
              break;
            }
          }
        }
        final body = source.substring(match.start, end + 1);
        if (!body.contains('tooltip')) {
          final line = source.substring(0, match.start).split('\n').length;
          offenders.add('${file.path}:$line');
        }
      }
    }

    expect(offenders, isEmpty,
        reason: 'IconButton thiếu tooltip: ${offenders.join(', ')}');
  });
}
