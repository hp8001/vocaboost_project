import '../../../core/constants/profile_constants.dart';

/// Quy tắc mục tiêu ngày — logic thuần Dart (không Flutter/Firebase).
abstract final class DailyGoalOptions {
  DailyGoalOptions._();

  /// [goal] hợp lệ khi nằm trong [min, max] và nằm trên bước [step]
  /// (tính từ min).
  static bool isValid(int goal) =>
      goal >= ProfileConstants.dailyGoalMin &&
      goal <= ProfileConstants.dailyGoalMax &&
      (goal - ProfileConstants.dailyGoalMin) % ProfileConstants.dailyGoalStep == 0;

  /// Trả số hợp lệ gần nhất với [goal] trong [min, max] theo bước [step]
  /// (để thanh trượt hiển thị đúng khi giá trị lưu không nằm trên bước —
  /// ví dụ 7 hoặc 100).
  static int snap(int goal) => snapBetween(
        goal,
        min: ProfileConstants.dailyGoalMin,
        max: ProfileConstants.dailyGoalMax,
        step: ProfileConstants.dailyGoalStep,
      );

  /// Cho [value], trả số hợp lệ gần nhất trong [min, max] theo bước [step].
  ///
  /// Khi đứng chính giữa hai nấc hợp lệ, chọn nấc nhỏ hơn. [max] không nhất
  /// thiết phải nằm trên bước [step]; nếu vậy [max] vẫn là chặn trên (giá trị
  /// hợp lệ cuối cùng nhỏ hơn [max]).
  static int snapBetween(
    int value, {
    required int min,
    required int max,
    required int step,
  }) {
    assert(step > 0);
    if (value <= min) return min;
    if (value >= max) return max;
    final lower = min + ((value - min) ~/ step) * step;
    final upper = lower + step;
    if (upper > max) return lower;
    final distanceLower = value - lower;
    final distanceUpper = upper - value;
    if (distanceLower < distanceUpper) return lower;
    if (distanceUpper < distanceLower) return upper;
    return lower; // hòa → chọn số nhỏ hơn
  }
}
