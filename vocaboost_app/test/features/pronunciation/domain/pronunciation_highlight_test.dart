import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_highlight.dart';

void main() {
  group('highlightPronunciationDifferences', () {
    test('giống nhau → toàn bộ match, đúng thứ tự', () {
      final result = highlightPronunciationDifferences('banana', 'banana');
      expect(
        result.map((h) => h.kind),
        [
          CharHighlightKind.match,
          CharHighlightKind.match,
          CharHighlightKind.match,
          CharHighlightKind.match,
          CharHighlightKind.match,
          CharHighlightKind.match,
        ],
      );
      expect(result.map((h) => h.char).join(), 'banana');
    });

    test('"bananal" vs "banana" → 6 match rồi extra \'l\' ở cuối (đúng thứ tự)', () {
      final result = highlightPronunciationDifferences('bananal', 'banana');
      expect(result.length, 7);
      expect(
        result.sublist(0, 6).map((h) => h.kind),
        everyElement(CharHighlightKind.match),
      );
      expect(result[6].kind, CharHighlightKind.extra);
      expect(result[6].char, 'l');
    });

    test('"banana" vs "bananal" → 6 match rồi missing \'l\' ở cuối', () {
      final result = highlightPronunciationDifferences('banana', 'bananal');
      expect(result.length, 7);
      expect(
        result.sublist(0, 6).map((h) => h.kind),
        everyElement(CharHighlightKind.match),
      );
      expect(result[6].kind, CharHighlightKind.missing);
      expect(result[6].char, 'l');
    });

    test('thay ký tự → substitute ở đúng vị trí, char lấy từ đích', () {
      final result = highlightPronunciationDifferences('banani', 'banana');
      expect(result.length, 6);
      expect(result[5].kind, CharHighlightKind.substitute);
      expect(result[5].char, 'a');
    });

    test('STT rỗng → toàn bộ missing (char từ đích)', () {
      final result = highlightPronunciationDifferences('', 'cat');
      expect(result.map((h) => h.kind), everyElement(CharHighlightKind.missing));
      expect(result.map((h) => h.char).join(), 'cat');
    });

    test('đích rỗng → toàn bộ extra (char từ STT)', () {
      final result = highlightPronunciationDifferences('cat', '');
      expect(result.map((h) => h.kind), everyElement(CharHighlightKind.extra));
      expect(result.map((h) => h.char).join(), 'cat');
    });

    test('hai lần chạy cho cùng kết quả (xác định)', () {
      final first = highlightPronunciationDifferences('bananal', 'banana');
      final second = highlightPronunciationDifferences('bananal', 'banana');
      expect(first, second);
    });
  });
}
