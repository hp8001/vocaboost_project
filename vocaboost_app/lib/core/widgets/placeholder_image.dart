import 'package:flutter/material.dart';

/// Khung ảnh placeholder theo wireframe (logo, avatar, thumbnail chủ đề/từ):
/// nền primary-container (`--pric`), icon màu `--pri` (mặc định) căn giữa.
/// Hỗ trợ hình vuông/thẻ/tròn với kích thước và bo tùy chọn.
class PlaceholderImage extends StatelessWidget {
  const PlaceholderImage({
    super.key,
    this.size,
    this.width,
    this.height,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.icon,
    this.iconSize,
    this.backgroundColor,
    this.foregroundColor,
  });

  /// Kích thước cạnh khi muốn hình vuông (tương đương width = height = size).
  final double? size;
  final double? width;
  final double? height;
  final double? borderRadius;
  final BoxShape shape;
  final IconData? icon;
  final double? iconSize;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final effectiveWidth = width ?? size;
    final effectiveHeight = height ?? size;
    final background = backgroundColor ?? scheme.primaryContainer;
    final foreground = foregroundColor ?? scheme.primary;
    final iconData = icon ?? Icons.image_outlined;
    final effectiveIconSize = iconSize ?? (size != null ? size! / 2 : 24);

    return Container(
      width: effectiveWidth,
      height: effectiveHeight,
      decoration: BoxDecoration(
        color: background,
        shape: shape,
        borderRadius: shape == BoxShape.circle
            ? null
            : BorderRadius.circular(borderRadius ?? 12),
      ),
      child: Center(
        child: Icon(iconData, size: effectiveIconSize, color: foreground),
      ),
    );
  }
}
