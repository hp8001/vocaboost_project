import 'package:flutter/material.dart';

import '../../domain/avatar_initials.dart';
import '../../domain/avatar_spec.dart';

/// Bảng 6 màu avatar dựng từ [ColorScheme] (KHÔNG hex).
///
/// Chỉ số màu = [AvatarColorIndex.of] (FNV-1a trên uid). Mỗi cặp
/// (nền, chữ) lấy từ hai slot của Material 3 có độ tương phản đủ
/// (container/on-container hoặc inverse).
abstract final class AvatarPalette {
  AvatarPalette._();

  /// Trả cặp (background, foreground) cho chỉ số [index] (0..5).
  static ({Color background, Color foreground}) colorFor(
    ColorScheme scheme,
    int index,
  ) {
    final palettes = <({Color background, Color foreground})>[
      (background: scheme.primaryContainer, foreground: scheme.onPrimaryContainer),
      (
        background: scheme.secondaryContainer,
        foreground: scheme.onSecondaryContainer,
      ),
      (
        background: scheme.tertiaryContainer,
        foreground: scheme.onTertiaryContainer,
      ),
      (background: scheme.errorContainer, foreground: scheme.onErrorContainer),
      (
        background: scheme.surfaceContainerHighest,
        foreground: scheme.onSurfaceVariant,
      ),
      (background: scheme.inversePrimary, foreground: scheme.onInverseSurface),
    ];
    return palettes[index % palettes.length];
  }
}

/// Avatar dùng chung cho màn Hồ sơ (và các nơi khác nếu cần).
///
/// Theo [AvatarSpec.of]:
/// - photoUrl https (có host) → ảnh mạng, có dự phòng chữ cái đầu khi đang
///   tải hoặc tải lỗi;
/// - ngược lại → vòng tròn màu cố định theo uid + chữ cái đầu (IN HOA).
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.displayName,
    required this.uid,
    this.photoUrl,
    this.radius = 20,
  });

  final String displayName;
  final String uid;
  final String? photoUrl;

  /// Bán kính avatar (default 20 → đường kính 40, theo wireframe L18).
  final double radius;

  @override
  Widget build(BuildContext context) {
    final spec = AvatarSpec.of(
      displayName: displayName,
      uid: uid,
      photoUrl: photoUrl,
    );

    final letter = AvatarInitials.of(displayName);
    final colorIndex = AvatarColorIndex.of(uid);

    return switch (spec) {
      NetworkAvatar(:final url) => _NetworkAvatar(
          url: url,
          radius: radius,
          placeholder: _InitialsAvatar(
            letter: letter,
            colorIndex: colorIndex,
            radius: radius,
          ),
        ),
      InitialsAvatar() => _InitialsAvatar(
          letter: letter,
          colorIndex: colorIndex,
          radius: radius,
        ),
    };
  }
}

/// Vòng tròn chữ cái đầu với màu cố định theo uid.
class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({
    required this.letter,
    required this.colorIndex,
    required this.radius,
  });

  final String letter;
  final int colorIndex;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AvatarPalette.colorFor(scheme, colorIndex);

    return Semantics(
      label: 'Ảnh đại diện',
      image: true,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: colors.background,
        child: Text(
          letter,
          style: TextStyle(
            fontSize: radius * 0.95,
            height: 1,
            color: colors.foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Avatar ảnh mạng (https): tải qua [Image.network], hiện [placeholder]
/// (chữ cái đầu) khi đang tải hoặc tải lỗi.
class _NetworkAvatar extends StatelessWidget {
  const _NetworkAvatar({
    required this.url,
    required this.radius,
    required this.placeholder,
  });

  final String url;
  final double radius;
  final Widget placeholder;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ảnh đại diện',
      image: true,
      child: ClipOval(
        child: Image.network(
          url,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return placeholder;
          },
          errorBuilder: (context, error, stackTrace) => placeholder,
        ),
      ),
    );
  }
}
