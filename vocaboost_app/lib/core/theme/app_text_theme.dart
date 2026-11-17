import 'package:flutter/material.dart';

/// TextTheme VocaBoost — ánh xạ từ các class chữ trong CSS wireframe
/// (docs/VocaBoost_wireframe_html/*.html), giữ nguyên cỡ chữ, line-height,
/// weight và letter-spacing.
///
/// Ánh xạ:
/// - .hs → headlineSmall (24/32, w400, ls 0)
/// - .tl → titleLarge (22/28, w400, ls 0)
/// - .tm → titleMedium (16/24, w500, ls .15)
/// - .bl → bodyLarge (16/24, w400, ls .5)
/// - .bm → bodyMedium (14/20, w400, ls .25)
/// - .bs → bodySmall (12/16, w400, ls .4)
/// - .ll → labelLarge (14/20, w500, ls .1)
/// - .lm → labelMedium (12/16, w500, ls .5)
/// - .tt → cùng số đo với .ll (titleSmall); hành vi cao 40 + clip 2 dòng
///   được xử lý ở widget (AppCard/AppTopBar…), không phải thuộc tính TextStyle.
abstract final class AppTextTheme {
  static TextTheme build() {
    const font = 'Roboto';
    return const TextTheme(
      headlineSmall: TextStyle(
        fontFamily: font,
        fontSize: 24,
        height: 32 / 24,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
      titleLarge: TextStyle(
        fontFamily: font,
        fontSize: 22,
        height: 28 / 22,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
      ),
      titleMedium: TextStyle(
        fontFamily: font,
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.15,
      ),
      bodyLarge: TextStyle(
        fontFamily: font,
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.5,
      ),
      bodyMedium: TextStyle(
        fontFamily: font,
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.25,
      ),
      bodySmall: TextStyle(
        fontFamily: font,
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.4,
      ),
      labelLarge: TextStyle(
        fontFamily: font,
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
      ),
      labelMedium: TextStyle(
        fontFamily: font,
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
      ),
      titleSmall: TextStyle(
        fontFamily: font,
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
      ),
    );
  }
}
