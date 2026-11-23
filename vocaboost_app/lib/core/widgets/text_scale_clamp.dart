import 'package:flutter/material.dart';

import '../constants/ui_constants.dart';

/// Bọc [child] bằng [MediaQuery.withClampedTextScaling] với mức tối đa
/// [UiConstants.maxTextScaleFactor] — giới hạn cỡ chữ hệ thống toàn app,
/// không đổi bố cục ở cỡ chữ mặc định.
class TextScaleClamp extends StatelessWidget {
  const TextScaleClamp({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: UiConstants.maxTextScaleFactor,
      child: child,
    );
  }
}
