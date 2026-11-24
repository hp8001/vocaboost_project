import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/normalize_text.dart';

void main() {
  group('normalizeForScoring', () {
    test('hoa/thường', () {
      expect(normalizeForScoring('Hello WORLD'), 'hello world');
    });

    test('dấu câu bị bỏ ("Family!" == "family")', () {
      expect(normalizeForScoring('Family!'), 'family');
    });

    test('nhiều khoảng trắng gộp thành 1', () {
      expect(normalizeForScoring('New   York'), 'new york');
    });

    test('chuỗi rỗng', () {
      expect(normalizeForScoring(''), '');
    });

    test('dấu nháy thẳng "don\'t" → "dont"', () {
      expect(normalizeForScoring("don't"), 'dont');
    });

    test('dấu nháy cong U+2019 "don’t" → "dont"', () {
      expect(normalizeForScoring('don\u2019t'), 'dont');
    });

    test('chữ có dấu bị bỏ (mẹ → m) — \\w của Dart chỉ khớp ASCII', () {
      expect(normalizeForScoring('mẹ'), 'm');
    });
  });
}
