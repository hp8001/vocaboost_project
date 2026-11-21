import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

enum StatusChipType { success, warning, error, info, primaryContainer, neutral }

/// Pill trạng thái (theo mẫu A02/L17):
/// - success: nền `--okc`, chữ `--ok`
/// - warning: nền `--warnc`, chữ `--warn`
/// - error: nền `--errc`, chữ `--err`
/// - info: nền `--secc`, chữ `--onsecc`
/// Kích thước: cao 32, bo 8, padding ngang 12, gap 8, chấm tròn 8px.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.type, required this.label});

  final StatusChipType type;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color background, Color foreground) = switch (type) {
      StatusChipType.success => (scheme.successContainer, scheme.success),
      StatusChipType.warning => (scheme.warningContainer, scheme.warning),
      StatusChipType.error => (scheme.errorContainer, scheme.error),
      StatusChipType.info => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      StatusChipType.primaryContainer =>
        (scheme.primaryContainer, scheme.onPrimaryContainer),
      StatusChipType.neutral =>
        (scheme.surfaceContainerHigh, scheme.onSurfaceVariant),
    };

    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: foreground, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}
