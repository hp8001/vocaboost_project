import 'package:flutter/material.dart';

/// Thanh tiêu đề VocaBoost theo wireframe (L02/L03/L04…):
/// - Cao 64, nền `--surface`, tiêu đề căn giữa (titleLarge).
/// - Leading đặt tại (4, 8), trailing tại (12, 8), đều trong khung 48×48.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;
  final Color? backgroundColor;
  final Color? foregroundColor;

  /// Chiều cao thanh tiêu đề theo CSS (px = dp).
  static const double preferredHeight = 64;

  @override
  Size get preferredSize => const Size.fromHeight(preferredHeight);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = foregroundColor ?? scheme.onSurface;

    return Container(
      height: preferredHeight,
      color: backgroundColor ?? scheme.surface,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 60),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(color: fg),
            ),
          ),
          if (leading != null)
            Positioned(
              left: 4,
              top: 8,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(child: leading),
              ),
            ),
          if (trailing != null)
            Positioned(
              right: 12,
              top: 8,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(child: trailing),
              ),
            ),
        ],
      ),
    );
  }
}
