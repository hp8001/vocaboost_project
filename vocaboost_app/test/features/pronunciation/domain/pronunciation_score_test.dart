import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/gamification_constants.dart';
import 'package:vocaboost_app/core/constants/pronunciation_constants.dart';
import 'package:vocaboost_app/core/utils/normalize_text.dart';
import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_score.dart';

void main() {
  group('calcPronunciationScore', () {
    test('chuỗi giống nhau = 100', () {
      expect(calcPronunciationScore('banana', 'banana'), 100.0);
    });

    test('qua normalizeForScoring: "Banana!" vs "banana" = 100', () {
      expect(
        calcPronunciationScore(
          normalizeForScoring('Banana!'),
          normalizeForScoring('banana'),
        ),
        100.0,
      );
    });

    test('qua normalizeForScoring: " BANANA  " vs "banana" = 100', () {
      expect(
        calcPronunciationScore(
          normalizeForScoring(' BANANA  '),
          normalizeForScoring('banana'),
        ),
        100.0,
      );
    });

    test('"bananal" vs "banana" ≈ 85.714 (good, 8 XP)', () {
      final score = calcPronunciationScore(
        normalizeForScoring('bananal'),
        normalizeForScoring('banana'),
      );
      expect(score, closeTo(85.714285714, 1e-6));
      expect(tierForScore(score), PronunciationTier.good);
      expect(xpForTier(tierForScore(score)), PronunciationConstants.goodXp);
    });

    test('"cat" vs "dog" = 0', () {
      expect(calcPronunciationScore('cat', 'dog'), 0.0);
    });

    test('cả hai rỗng → 0.0 (tránh chia cho 0)', () {
      expect(calcPronunciationScore('', ''), 0.0);
    });

    test('kẹp không âm khi dist > max', () {
      // "abc" vs "" → max = 3, dist = 3 → 0.0
      expect(calcPronunciationScore('abc', ''), 0.0);
    });
  });

  group('tierForScore (mốc, so trên giá trị chưa làm tròn)', () {
    test('100 → excellent', () {
      expect(tierForScore(100), PronunciationTier.excellent);
    });

    test('90 → excellent (biên dưới)', () {
      expect(tierForScore(90), PronunciationTier.excellent);
    });

    test('89.99 → good', () {
      expect(tierForScore(89.99), PronunciationTier.good);
    });

    test('70 → good (biên dưới)', () {
      expect(tierForScore(70), PronunciationTier.good);
    });

    test('69.99 → fair', () {
      expect(tierForScore(69.99), PronunciationTier.fair);
    });

    test('50 → fair (biên dưới)', () {
      expect(tierForScore(50), PronunciationTier.fair);
    });

    test('49.99 → needsWork', () {
      expect(tierForScore(49.99), PronunciationTier.needsWork);
    });

    test('0 → needsWork', () {
      expect(tierForScore(0), PronunciationTier.needsWork);
    });
  });

  group('xpForTier', () {
    test('excellent = 15, good = 8, fair/needsWork = 0', () {
      expect(
        xpForTier(PronunciationTier.excellent),
        PronunciationConstants.excellentXp,
      );
      expect(xpForTier(PronunciationTier.good), PronunciationConstants.goodXp);
      expect(xpForTier(PronunciationTier.fair), 0);
      expect(xpForTier(PronunciationTier.needsWork), 0);
    });

    test('mọi tier ≤ GamificationConstants.maxXpPerWord', () {
      for (final tier in PronunciationTier.values) {
        expect(
          xpForTier(tier),
          lessThanOrEqualTo(GamificationConstants.maxXpPerWord),
        );
      }
    });
  });
}
