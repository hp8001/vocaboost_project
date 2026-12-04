import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/levenshtein.dart';

void main() {
  group('levenshteinDistance', () {
    test('rỗng/rỗng = 0', () {
      expect(levenshteinDistance('', ''), 0);
    });

    test('rỗng/chuỗi khác = độ dài chuỗi kia', () {
      expect(levenshteinDistance('', 'banana'), 6);
      expect(levenshteinDistance('banana', ''), 6);
    });

    test('giống nhau = 0', () {
      expect(levenshteinDistance('banana', 'banana'), 0);
    });

    test('thay 1 ký tự', () {
      expect(levenshteinDistance('cat', 'bat'), 1);
    });

    test('chèn 1 ký tự', () {
      expect(levenshteinDistance('cat', 'chat'), 1);
    });

    test('xóa 1 ký tự', () {
      expect(levenshteinDistance('chat', 'cat'), 1);
    });

    test('"kitten" vs "sitting" = 3', () {
      expect(levenshteinDistance('kitten', 'sitting'), 3);
    });

    test('đối xứng', () {
      expect(
        levenshteinDistance('flaw', 'lawn'),
        levenshteinDistance('lawn', 'flaw'),
      );
    });
  });
}
