import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_attempt.dart';
import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_highlight.dart';
import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_score.dart';

void main() {
  group('scorePronunciationAttempt', () {
    test('"bananal" vs "banana": raw ≈85.714 → score 86, tier good', () {
      final attempt = scorePronunciationAttempt(
        target: 'banana',
        recognizedWords: 'bananal',
      );

      expect(attempt.targetText, 'banana');
      expect(attempt.recognizedText, 'bananal');
      expect(attempt.score, 86);
      expect(attempt.tier, PronunciationTier.good);
      // 6 ký tự khớp + 1 ký tự thừa 'l' cuối.
      expect(attempt.highlights.length, 7);
      expect(
        attempt.highlights.where((h) => h.kind == CharHighlightKind.match).length,
        6,
      );
      expect(attempt.highlights.last.kind, CharHighlightKind.extra);
      expect(attempt.highlights.last.char, 'l');
    });

    test('"Banana!" vs "banana": chuẩn hóa → 100, tier excellent', () {
      final attempt = scorePronunciationAttempt(
        target: 'banana',
        recognizedWords: 'Banana!',
      );

      expect(attempt.score, 100);
      expect(attempt.tier, PronunciationTier.excellent);
      expect(attempt.recognizedText, 'banana');
    });

    test('làm tròn: 89.5 → 90 → excellent', () {
      // Hai chuỗi dài 200, khác 21 ký tự → raw = (200-21)*100/200 = 89.5.
      final attempt = scorePronunciationAttempt(
        target: 'a' * 200,
        recognizedWords: 'a' * 179 + 'b' * 21,
      );

      expect(attempt.score, 90);
      expect(attempt.tier, PronunciationTier.excellent);
    });

    test('làm tròn: 69.5 → 70 → good', () {
      // Khác 61 ký tự → raw = (200-61)*100/200 = 69.5.
      final attempt = scorePronunciationAttempt(
        target: 'a' * 200,
        recognizedWords: 'a' * 139 + 'b' * 61,
      );

      expect(attempt.score, 70);
      expect(attempt.tier, PronunciationTier.good);
    });

    test('chuỗi rỗng → 0 → needsWork', () {
      final attempt = scorePronunciationAttempt(
        target: 'banana',
        recognizedWords: '',
      );

      expect(attempt.score, 0);
      expect(attempt.tier, PronunciationTier.needsWork);
    });
  });
}
