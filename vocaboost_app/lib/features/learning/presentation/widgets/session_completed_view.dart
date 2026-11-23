import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../domain/session_summary.dart';

/// Màn tổng kết cuối phiên (dùng chung cho Ôn tập L05 và các chế độ kiểm tra
/// P7b). Được tách từ `ReviewScreen._CompletedView` — giữ nguyên hành vi và
/// nhãn của màn Ôn tập (test cũ không đổi).
class SessionCompletedView extends StatelessWidget {
  const SessionCompletedView({
    super.key,
    required this.summary,
    this.doneLabel = 'Xong',
    required this.onDone,
  });

  final SessionSummary summary;
  final String doneLabel;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Hoàn thành phiên học',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 24),
            SessionSummaryRow(label: 'Từ đã ôn', value: '${summary.wordsStudied}'),
            SessionSummaryRow(label: 'Đúng', value: '${summary.correctCount}'),
            SessionSummaryRow(label: 'Sai', value: '${summary.incorrectCount}'),
            const SizedBox(height: 24),
            AppButton(
              label: doneLabel,
              onPressed: onDone,
            ),
          ],
        ),
      ),
    );
  }
}

/// Một hàng “nhãn – giá trị” trong màn tổng kết phiên.
class SessionSummaryRow extends StatelessWidget {
  const SessionSummaryRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
