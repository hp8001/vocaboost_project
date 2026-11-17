import 'package:flutter/material.dart';

/// Thanh tiến độ theo CSS (L02/L04/L13/L18):
/// - Khối ngoài cao 12 (mặc định), rãnh cao 4dp, bo 2.
/// - Rãnh nền `--secc`; phần lấp đầy màu `--pri`.
/// - Chấm tròn 4px ở cuối rãnh (mặc định bật, có thể tắt).
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({
    super.key,
    required this.value,
    this.height = 12,
    this.showEndDot = true,
    this.trackColor,
    this.progressColor,
    this.endDotColor,
  });

  /// Giá trị 0.0–1.0 (tự clamp).
  final double value;
  final double height;
  final bool showEndDot;
  final Color? trackColor;
  final Color? progressColor;
  final Color? endDotColor;

  static const double _trackHeight = 4;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final track = trackColor ?? scheme.secondaryContainer;
    final progress = progressColor ?? scheme.primary;
    final dot = endDotColor ?? scheme.primary;
    final clamped = value.clamp(0.0, 1.0).toDouble();

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final trackTop = (height - _trackHeight) / 2;
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: trackTop,
                height: _trackHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: track,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: trackTop,
                width: constraints.maxWidth * clamped,
                height: _trackHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: progress,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (showEndDot)
                Positioned(
                  right: 0,
                  top: (height - 4) / 2,
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
