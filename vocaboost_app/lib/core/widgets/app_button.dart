import 'package:flutter/material.dart';

enum AppButtonVariant { filled, outlined, text, danger }

/// Nút VocaBoost theo CSS `.btn` / `.btnw`:
/// - Cao 40, bo 20, padding ngang 24 (variant text: 12), gap icon–chữ 8.
/// - Vùng chạm tối thiểu 48 (bọc trong khung cao 48).
/// - Variants:
///   * filled: nền primary, chữ onPrimary
///   * outlined: viền outlineVariant, chữ primary
///   * text: chữ primary
///   * danger: outlined màu error (chưa có mẫu filled-danger trong HTML —
///     đã được user duyệt phương án này).
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.filled,
    this.icon,
    this.expanded = false,
    this.horizontalPadding = 24,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final Widget? icon;
  final bool expanded;

  /// Padding ngang của phần thân nút (bên trong khung chạm 48). Mặc định 24
  /// theo CSS `.btn`; để nhỏ hơn (vd. 8 trong hàng 4 nút rating L04) khi
  /// hàng chật — không đổi hành vi các chỗ dùng cũ.
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.labelLarge;

    final Color background;
    final Color foreground;
    final Color border;
    switch (variant) {
      case AppButtonVariant.filled:
        background = scheme.primary;
        foreground = scheme.onPrimary;
        border = Colors.transparent;
      case AppButtonVariant.outlined:
        background = Colors.transparent;
        foreground = scheme.primary;
        border = scheme.outlineVariant;
      case AppButtonVariant.text:
        background = Colors.transparent;
        foreground = scheme.primary;
        border = Colors.transparent;
      case AppButtonVariant.danger:
        background = Colors.transparent;
        foreground = scheme.error;
        border = scheme.error;
    }

    final showBorder = variant == AppButtonVariant.outlined || variant == AppButtonVariant.danger;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 48,
          width: expanded ? double.infinity : null,
          child: Center(
            child: AnimatedOpacity(
              opacity: onPressed == null ? 0.38 : 1,
              duration: const Duration(milliseconds: 150),
              child: Container(
                height: 40,
                padding: EdgeInsets.symmetric(
                  horizontal: variant == AppButtonVariant.text ? 12 : horizontalPadding,
                ),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(20),
                  border: showBorder ? Border.all(color: border, width: 1) : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      icon!,
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textStyle?.copyWith(color: foreground),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
