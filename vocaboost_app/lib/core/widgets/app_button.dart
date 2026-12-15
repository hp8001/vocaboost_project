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

    final enabled = onPressed != null;

    // Phần thân nút NHÌN THẤY (cao 40, bo 20). Khi [expanded] = true nút kéo
    // giãn đầy bề ngang khung cha (khớp CSS `.btn width:100%`) và nội dung được
    // căn giữa; khi [expanded] = false nút co gọn bao quanh chữ + padding.
    // LƯU Ý: KHÔNG đặt alignment trên Container (Container có alignment sẽ mở
    // rộng full-width khi có constraint cha). Thay vào đó dùng Row với
    // mainAxisSize theo [expanded] + mainAxisAlignment.center để căn giữa nội
    // dung chỉ khi nút full-width.
    final visibleButton = Container(
      height: 40,
      width: expanded ? double.infinity : null,
      padding: EdgeInsets.symmetric(
        horizontal: variant == AppButtonVariant.text ? 12 : horizontalPadding,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: showBorder ? Border.all(color: border, width: 1) : null,
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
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
    );

    // Vùng chạm tối thiểu 48 = phần nút nhìn thấy (cao 40) + 4px đệm dọc vô
    // hình mỗi bên (qua Padding). GestureDetector bao đúng kích thước này, nên
    // vùng chạm luôn bám sát bề ngang nút (expanded → full-width; ngược lại →
    // gọn theo nội dung), không phình thừa sang hai bên. Hiệu ứng nhấn/focus/
    // hover do InkWell vẽ trong đúng phần nhìn thấy 40×W (bo 20), không tràn ra
    // phần đệm dọc.
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: enabled ? onPressed : null,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          key: const ValueKey('AppButtonTouchTarget'),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: enabled ? onPressed : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: InkWell(
              onTap: enabled ? onPressed : null,
              customBorder: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: AnimatedOpacity(
                opacity: enabled ? 1 : 0.38,
                duration: const Duration(milliseconds: 150),
                child: visibleButton,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
