import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Điều hướng quay lại có fallback.
///
/// Nếu ngăn xếp còn trang phía dưới (`canPop`) thì pop về trang đó;
/// ngược lại (mở thẳng/deep-link, không có trang để quay về) thì `go` tới
/// [fallbackPath] — tránh cảnh "không có gì để Back" (nút Back chết).
void popOrGo(BuildContext context, String fallbackPath) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallbackPath);
  }
}
