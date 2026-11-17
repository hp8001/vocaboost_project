import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Thẻ VocaBoost theo CSS `.card`: nền `--lowest`, viền 1px `--olv`,
/// bo 12. Hỗ trợ tùy chọn padding/margin và chạm.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    this.child,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.borderSide,
    this.borderRadius = 12,
    this.onTap,
  });

  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final BorderSide? borderSide;
  final double borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(borderRadius);
    final color = backgroundColor ?? scheme.surfaceContainerLowest;
    final side = borderSide ?? const BorderSide(color: AppColors.outlineVariant, width: 1);

    if (onTap == null) {
      return Container(
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: radius,
          border: Border.all(color: side.color, width: side.width),
        ),
        child: child,
      );
    }

    return Container(
      margin: margin,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: side.color, width: side.width),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: padding ?? EdgeInsets.zero,
            child: child,
          ),
        ),
      ),
    );
  }
}
