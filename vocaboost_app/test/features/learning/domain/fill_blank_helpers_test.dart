import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/fill_blank_helpers.dart';

void main() {
  group('buildFillBlankHint', () {
    test('từ đơn: mother → "m _ _ _ _ _", 6 chữ cái', () {
      final h = buildFillBlankHint('mother');
      expect(h.hint, 'm _ _ _ _ _');
      expect(h.letterCount, 6);
    });

    test('từ 1 chữ cái', () {
      final h = buildFillBlankHint('a');
      expect(h.hint, 'a');
      expect(h.letterCount, 1);
    });

    test('cụm hai từ: giữ nguyên khoảng trắng giữa 2 token', () {
      final h = buildFillBlankHint('ice cream');
      expect(h.hint, 'i _ _ c _ _ _ _');
      expect(h.letterCount, 8);
    });

    test('từ có gạch nối: giữ nguyên "-"', () {
      final h = buildFillBlankHint('well-being');
      expect(h.hint, 'w _ _ _ - b _ _ _ _');
      expect(h.letterCount, 9);
    });

    test('từ có dấu nháy: giữ nguyên dấu nháy', () {
      final h = buildFillBlankHint("don't");
      expect(h.hint, "d _ _ ' t");
      expect(h.letterCount, 4);
    });
  });

  group('buildSentenceWithBlank', () {
    test('khớp ở đầu câu', () {
      expect(buildSentenceWithBlank('Mother cooks dinner.', 'mother'),
          '______ cooks dinner.');
    });

    test('khớp ở giữa câu', () {
      expect(buildSentenceWithBlank('My mother cooks dinner.', 'mother'),
          'My ______ cooks dinner.');
    });

    test('khớp ở cuối câu', () {
      expect(buildSentenceWithBlank('I love my mother.', 'mother'),
          'I love my ______.');
    });

    test('không phân biệt hoa/thường', () {
      expect(buildSentenceWithBlank('MOTHER and father', 'mother'),
          '______ and father');
    });

    test('thay MỌI lần xuất hiện', () {
      expect(buildSentenceWithBlank('mother and mother', 'mother'),
          '______ and ______');
    });

    test('biến thể không khớp nguyên từ → null', () {
      expect(buildSentenceWithBlank('families are great', 'family'), isNull);
    });

    test('exampleEn rỗng → null', () {
      expect(buildSentenceWithBlank('', 'family'), isNull);
    });

    test('word rỗng → null', () {
      expect(buildSentenceWithBlank('My family is nice.', ''), isNull);
    });
  });
}
