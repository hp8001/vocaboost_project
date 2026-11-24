import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Thanh phản hồi dùng chung cho các màn kiểm tra (L14/L15 — P7b).
///
/// Tách từ `QuizScreen._FeedbackBar`; hành vi và giao diện giữ nguyên như
/// Trắc nghiệm: nền success/error container, icon check/info_outline, chữ
/// titleMedium cùng màu.
class AppFeedbackBar extends StatelessWidget {
  const AppFeedbackBar({
    super.key,
    required this.isCorrect,
    required this.message,
  });

  final bool isCorrect;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = isCorrect ? scheme.successContainer : scheme.errorContainer;
    final foreground = isCorrect ? scheme.success : scheme.error;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            isCorrect ? Icons.check : Icons.info_outline,
            color: foreground,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.titleMedium?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}
