import 'package:flutter/material.dart';

/// Bảng màu VocaBoost — ánh xạ 1:1 từ biến CSS `:root` trong
/// docs/VocaBoost_wireframe_html/*.html (đúng mã hex nguyên gốc).
///
/// Ghi chú:
/// - Biến `--mark` (đỏ badge chú thích) KHÔNG được đưa vào app.
/// - `success`/`successContainer`/`warning`/`warningContainer` không thuộc
///   ColorScheme chuẩn của Material 3, được giữ riêng ở đây.
abstract final class AppColors {
  // # Màu nền / bề mặt (tonal surface levels)
  static const surface = Color(0xFFF8F9FF); // --surface
  static const lowest = Color(0xFFFFFFFF); // --lowest
  static const surfaceContainerLow = Color(0xFFF2F3FA); // --scl
  static const surfaceContainer = Color(0xFFECEDF4); // --sc
  static const surfaceContainerHigh = Color(0xFFE6E8EF); // --sch
  static const surfaceContainerHighest = Color(0xFFE0E2E9); // --sce

  // # Chữ / đường viền
  static const onSurface = Color(0xFF191C20); // --on
  static const onSurfaceVariant = Color(0xFF43474E); // --onv
  static const outline = Color(0xFF73777F); // --ol
  static const outlineVariant = Color(0xFFC3C6CF); // --olv

  // # Primary
  static const primary = Color(0xFF1565C0); // --pri
  static const onPrimary = Color(0xFFFFFFFF); // --onpri
  static const primaryContainer = Color(0xFFD6E4FF); // --pric
  static const onPrimaryContainer = Color(0xFF00315E); // --onpric

  // # Secondary (chỉ có container trong CSS)
  static const secondaryContainer = Color(0xFFD7E3F8); // --secc
  static const onSecondaryContainer = Color(0xFF101C2B); // --onsecc

  // # Error
  static const error = Color(0xFFBA1A1A); // --err
  static const errorContainer = Color(0xFFFFDAD6); // --errc

  // # Trạng thái bổ sung (ngoài ColorScheme chuẩn)
  static const success = Color(0xFF1B7F4B); // --ok
  static const successContainer = Color(0xFFD4F0DE); // --okc
  static const warning = Color(0xFFA15C00); // --warn
  static const warningContainer = Color(0xFFFFE7BF); // --warnc
}

/// Extension truy cập màu trạng thái (ngoài ColorScheme chuẩn của Material 3).
extension StatusColorsX on ColorScheme {
  Color get success => AppColors.success;
  Color get successContainer => AppColors.successContainer;
  Color get warning => AppColors.warning;
  Color get warningContainer => AppColors.warningContainer;
}
