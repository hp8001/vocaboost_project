import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/gamification_constants.dart';
import 'package:vocaboost_app/features/gamification/domain/level_calculator.dart';

void main() {
  const calculator = LevelCalculator();
  final thresholds = GamificationConstants.levelXpThresholds;

  group('LevelCalculator.level', () {
    test('biên ±1 của cả 15 ngưỡng', () {
      for (var i = 0; i < thresholds.length; i++) {
        final t = thresholds[i];
        // Tại đúng ngưỡng → cấp i+1.
        expect(calculator.progressFor(t).level, i + 1,
            reason: 'ngưỡng $t → cấp ${i + 1}');
        // Dưới ngưỡng 1 XP → cấp i (riêng ngưỡng 0: âm → kẹp 1).
        if (t > 0) {
          expect(calculator.progressFor(t - 1).level, i,
              reason: 'ngưỡng ${t - 1} → cấp $i');
        }
      }
    });

    test('âm → 1', () {
      expect(calculator.progressFor(-5).level, 1);
      expect(calculator.progressFor(-1000).level, 1);
    });

    test('≥ 18000 → 15', () {
      expect(calculator.progressFor(18000).level, 15);
      expect(calculator.progressFor(20000).level, 15);
    });
  });

  group('LevelCalculator.fraction/label/nextLevelThreshold', () {
    test('vd cấp 3 với 380 XP → 380/500 XP, fraction 0.52', () {
      final p = calculator.progressFor(380);
      expect(p.level, 3);
      expect(p.label, '380/500 XP');
      expect(p.fraction, closeTo(0.52, 0.0001));
      expect(p.nextLevelThreshold, 500);
    });

    test('0 XP → cấp 1, fraction 0, nhãn 0/100 XP', () {
      final p = calculator.progressFor(0);
      expect(p.level, 1);
      expect(p.fraction, 0.0);
      expect(p.label, '0/100 XP');
      expect(p.nextLevelThreshold, 100);
    });

    test('đúng ngưỡng → fraction 0', () {
      final p = calculator.progressFor(100);
      expect(p.level, 2);
      expect(p.fraction, 0.0);
      expect(p.label, '100/250 XP');
      expect(p.nextLevelThreshold, 250);
    });

    test('cấp tối đa: fraction 1.0, nhãn không có mẫu số, nextLevelThreshold null',
        () {
      final p = calculator.progressFor(20000);
      expect(p.level, 15);
      expect(p.fraction, 1.0);
      expect(p.label, '20000 XP');
      expect(p.nextLevelThreshold, isNull);
    });

    test('nextLevelThreshold đúng cho từng cấp', () {
      for (var i = 0; i < thresholds.length; i++) {
        final p = calculator.progressFor(thresholds[i]);
        if (i + 1 < thresholds.length) {
          expect(p.nextLevelThreshold, thresholds[i + 1]);
        } else {
          expect(p.nextLevelThreshold, isNull);
        }
      }
    });
  });
}
