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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Leading giữ vị trí cũ: ô 48×48 tại x=4, canh giữa dọc (top=8).
          if (leading != null)
            SizedBox(width: 56, child: Center(child: leading))
          else
            const SizedBox(width: 16),
          // Tiêu đề nằm trong vùng giữa leading và trailing → không bao giờ đè
          // lên trailing dù chữ to (cắt bằng ellipsis, một dòng).
          Expanded(
            child: Center(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: fg),
              ),
            ),
          ),
          if (trailing != null)
            Padding(
              // Chữ trailing căn phải lề 16 (theo HTML L14/L15 'n/N' và L05
              // 'Còn N từ', class 'bm onv'); nút/biểu tượng vẫn cách phải 12
              // như cũ. Với chữ: kích thước tự nhiên (một dòng, rộng theo nội
              // dung); với nút/biểu tượng: giữ hộp tối thiểu 48×48 để chạm.
              padding: EdgeInsets.only(right: trailing is Text ? 16 : 12),
              child: trailing is Text
                  ? trailing
                  : Center(
                      child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(minWidth: 48, minHeight: 48),
                        child: trailing,
                      ),
                    ),
            )
          else
            const SizedBox(width: 16),
        ],
      ),
    );
  }
}
