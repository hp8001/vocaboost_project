import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';

/// View lỗi dùng chung cho các màn kiểm tra (P7b) — tách từ
/// `QuizScreen._ErrorView`; giao diện giữ nguyên.
class QuizErrorView extends StatelessWidget {
  const QuizErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'Thử lại',
              variant: AppButtonVariant.outlined,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

/// View trống dùng chung cho các màn kiểm tra (P7b) — tách từ
/// `QuizScreen._EmptyView`; giao diện giữ nguyên.
class QuizEmptyView extends StatelessWidget {
  const QuizEmptyView({super.key, required this.onLearnNew});

  final VoidCallback onLearnNew;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Hãy học thêm từ',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Bạn cần học ít nhất 4 từ để bắt đầu bài kiểm tra.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            AppButton(
              label: 'Học từ mới',
              onPressed: onLearnNew,
            ),
          ],
        ),
      ),
    );
  }
}
