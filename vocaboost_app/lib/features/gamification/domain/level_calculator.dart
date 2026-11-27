import 'dart:math' as math;

import '../../../core/constants/gamification_constants.dart';

/// Kết quả tính cấp độ từ tổng XP.
class LevelProgress {
  const LevelProgress({
    required this.level,
    required this.fraction,
    required this.label,
    required this.nextLevelThreshold,
  });

  /// Cấp hiện tại, kẹp trong [1, 15].
  final int level;

  /// Tiến độ đến cấp kế tiếp, trong [0.0, 1.0] (cấp tối đa luôn 1.0).
  final double fraction;

  /// Nhãn hiển thị: "totalXP/nextThreshold XP" (vd "380/500 XP");
  /// cấp tối đa: "totalXP XP" (vd "20000 XP", không có mẫu số).
  final String label;

  /// Ngưỡng XP của cấp kế tiếp; null khi ở cấp tối đa (15).
  final int? nextLevelThreshold;
}

/// Tính cấp độ theo bảng level_xp_thresholds của plan v33.
class LevelCalculator {
  const LevelCalculator();

  LevelProgress progressFor(int totalXp) {
    final thresholds = GamificationConstants.levelXpThresholds;

    var level = 0;
    for (final threshold in thresholds) {
      if (totalXp >= threshold) level++;
    }
    level = math.max(1, math.min(level, thresholds.length));

    final current = thresholds[level - 1];
    final next = level < thresholds.length ? thresholds[level] : null;

    double fraction;
    String label;
    if (next == null) {
      fraction = 1.0;
      label = '$totalXp XP';
    } else {
      final span = next - current;
      fraction = span <= 0
          ? 1.0
          : math.max(0.0, math.min(1.0, (totalXp - current) / span));
      label = '$totalXp/$next XP';
    }

    return LevelProgress(
      level: level,
      fraction: fraction,
      label: label,
      nextLevelThreshold: next,
    );
  }
}
