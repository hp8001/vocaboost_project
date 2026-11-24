import 'package:flutter/material.dart';

/// Bọc PopScope dùng chung cho các màn kiểm tra (P7b) — chặn thoát hệ thống
/// và chuyển sang [onBack] (thoát sớm + invalidate mastery + popOrGo).
class QuizPopScope extends StatelessWidget {
  const QuizPopScope({super.key, required this.onBack, required this.child});

  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) onBack();
      },
      child: child,
    );
  }
}
