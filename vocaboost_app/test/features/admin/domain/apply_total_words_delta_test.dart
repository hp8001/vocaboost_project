import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/admin/domain/apply_total_words_delta.dart';

void main() {
  group('applyTotalWordsDelta', () {
    test('cộng delta thường', () {
      expect(applyTotalWordsDelta(5, 1), 6);
      expect(applyTotalWordsDelta(0, 0), 0);
      expect(applyTotalWordsDelta(10, -5), 5);
    });

    test('biên 0 − 1 = 0 (không âm)', () {
      expect(applyTotalWordsDelta(0, -1), 0);
    });

    test('clamp khi delta làm âm sâu', () {
      expect(applyTotalWordsDelta(2, -10), 0);
    });
  });

  group('totalWordsDelta', () {
    test('true → false = −1', () {
      expect(totalWordsDelta(wasActive: true, willBeActive: false), -1);
    });

    test('false → true = +1', () {
      expect(totalWordsDelta(wasActive: false, willBeActive: true), 1);
    });

    test('không đổi = 0', () {
      expect(totalWordsDelta(wasActive: true, willBeActive: true), 0);
      expect(totalWordsDelta(wasActive: false, willBeActive: false), 0);
    });
  });
}
