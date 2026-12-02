import 'package:flutter/material.dart';

import '../../../../core/utils/date_utils.dart';
import '../../domain/badge_definition.dart';
import '../../domain/badge_shelf_builder.dart';

/// Icon huy hiệu: dữ liệu seed dùng emoji (vd "🌱") → vẽ bằng Text; giá trị
/// không phải emoji → icon dự phòng (không thêm asset/package).
class BadgeIcon extends StatelessWidget {
  const BadgeIcon({
    super.key,
    required this.icon,
    this.size = 48,
    this.color,
    this.backgroundColor,
    this.borderRadius = 12,
  });

  final String icon;
  final double size;
  final Color? color;
  final Color? backgroundColor;
  final double borderRadius;

  bool get _isEmoji {
    if (icon.isEmpty) return false;
    for (final rune in icon.runes) {
      if (rune <= 0x007F) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: _isEmoji
          ? Text(icon, style: TextStyle(fontSize: size * 0.5))
          : Icon(
              Icons.emoji_events,
              size: size * 0.5,
              color: color ?? scheme.primary,
            ),
    );
  }
}

/// Hộp thoại "Huy hiệu mới!" (L09 khung 2): icon lớn phóng to dần (bỏ hiệu
/// ứng khi MediaQuery.disableAnimations), dòng tiêu đề, tên, mô tả, nút
/// "Tuyệt vời". Đóng bằng bất kỳ cách nào đều pop trả kết quả (màn gọi
/// markNotified sau khi dialog đóng mà màn còn mounted).
class BadgeUnlockDialog extends StatelessWidget {
  const BadgeUnlockDialog({super.key, required this.badge});

  final BadgeDefinition badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final animate = !MediaQuery.of(context).disableAnimations;

    final icon = BadgeIcon(
      icon: badge.icon,
      size: 96,
      backgroundColor: scheme.primaryContainer,
      borderRadius: 24,
      color: scheme.onPrimaryContainer,
    );

    return Dialog(
      backgroundColor: scheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (animate)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: icon,
              )
            else
              icon,
            const SizedBox(height: 16),
            Text(
              'Huy hiệu mới!',
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(badge.nameVi, textAlign: TextAlign.center, style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              badge.description,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tuyệt vời'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hộp thoại chi tiết huy hiệu (bổ sung ngoài wireframe): tên, mô tả,
/// trạng thái đạt/ngày đạt (theo giờ Việt Nam UTC+7).
Future<void> showBadgeDetailDialog(BuildContext context, BadgeShelfItem item) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      final textTheme = Theme.of(context).textTheme;
      final statusText = item.earned
          ? 'Đã đạt ngày ${formatVietnamDate(item.earnedAt!)}'
          : 'Chưa đạt';
      return AlertDialog(
        title: Text(item.definition.nameVi, textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BadgeIcon(
              icon: item.definition.icon,
              size: 64,
              backgroundColor: item.earned ? scheme.primaryContainer : null,
              color: scheme.onPrimaryContainer,
            ),
            const SizedBox(height: 12),
            Text(
              item.definition.description,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Text(
              statusText,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Đóng'),
          ),
        ],
      );
    },
  );
}
