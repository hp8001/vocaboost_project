import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/profile/domain/daily_goal_options.dart';

void main() {
  group('DailyGoalOptions.isValid', () {
    test('các giá trị đúng bước hợp lệ', () {
      expect(DailyGoalOptions.isValid(5), isTrue);
      expect(DailyGoalOptions.isValid(10), isTrue);
      expect(DailyGoalOptions.isValid(15), isTrue);
      expect(DailyGoalOptions.isValid(30), isTrue);
    });

    test('giá trị không nằm trên bước bị từ chối', () {
      expect(DailyGoalOptions.isValid(7), isFalse);
      expect(DailyGoalOptions.isValid(12), isFalse);
    });

    test('ngoài khoảng bị từ chối', () {
      expect(DailyGoalOptions.isValid(0), isFalse);
      expect(DailyGoalOptions.isValid(4), isFalse);
      expect(DailyGoalOptions.isValid(31), isFalse);
    });
  });

  group('DailyGoalOptions.snap', () {
    test('7 → 5 (nấc gần nhất thấp hơn)', () {
      expect(DailyGoalOptions.snap(7), 5);
    });

    test('12 → 10', () {
      expect(DailyGoalOptions.snap(12), 10);
    });

    test('100 → 30 (chặn trên)', () {
      expect(DailyGoalOptions.snap(100), 30);
    });

    test('0 → 5 (chặn dưới)', () {
      expect(DailyGoalOptions.snap(0), 5);
    });

    test('-3 → 5 (chặn dưới)', () {
      expect(DailyGoalOptions.snap(-3), 5);
    });

    test('15 giữ nguyên (đúng bước)', () {
      expect(DailyGoalOptions.snap(15), 15);
    });
  });

  group('DailyGoalOptions.snapBetween', () {
    test('hòa giữa hai nấc → chọn số nhỏ hơn', () {
      // Đứng chính giữa 0 và 10 (cách đều 5) → chọn 0.
      expect(DailyGoalOptions.snapBetween(5, min: 0, max: 100, step: 10), 0);
    });

    test('gần nấc trên hơn → chọn nấc trên', () {
      expect(DailyGoalOptions.snapBetween(7, min: 0, max: 100, step: 10), 10);
    });

    test('gần nấc dưới hơn → chọn nấc dưới', () {
      expect(DailyGoalOptions.snapBetween(4, min: 0, max: 100, step: 10), 0);
    });
  });
}
