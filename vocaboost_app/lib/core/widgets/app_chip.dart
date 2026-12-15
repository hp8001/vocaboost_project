import 'package:flutter/material.dart';

/// Chip dạng pill theo CSS `.chip`: cao 32, bo 8, padding ngang 12, gap 6.
/// - Trạng thái chọn: nền `--secc`, chữ `--onsecc`, viền trong suốt
///   (kèm icon check 16 nếu [showCheckWhenSelected]).
/// - Không chọn: nền trong suốt, chữ `--onv`, viền `--olv`.
/// Mặc định dùng labelLarge — khớp cách dùng thực tế trong L13_vocab_list
/// (class `chip ll`; đã được user duyệt).
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    this.showCheckWhenSelected = true,
    this.selectedColor,
    this.selectedForegroundColor,
    this.unselectedColor,
    this.unselectedForegroundColor,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? icon;
  final bool showCheckWhenSelected;
  final Color? selectedColor;
  final Color? selectedForegroundColor;
  final Color? unselectedColor;
  final Color? unselectedForegroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = selected
        ? (selectedColor ?? scheme.secondaryContainer)
        : (unselectedColor ?? Colors.transparent);
    final foreground = selected
        ? (selectedForegroundColor ?? scheme.onSecondaryContainer)
        : (unselectedForegroundColor ?? scheme.onSurfaceVariant);
    final border = selected ? Colors.transparent : scheme.outlineVariant;

    Widget content() => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              icon!,
              const SizedBox(width: 6),
            ],
            if (selected && showCheckWhenSelected) ...[
              Icon(Icons.check, size: 16, color: foreground),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(color: foreground),
            ),
          ],
        );

    Widget pill() => Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: border, width: 1),
          ),
          child: content(),
        );

    if (onTap == null) {
      return pill();
    }

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 48,
          child: Align(alignment: Alignment.center, child: pill()),
        ),
      ),
    );
  }
}
