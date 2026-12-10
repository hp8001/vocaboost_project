import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../gamification/domain/daily_goal_progress.dart';
import '../../../statistics/domain/forecast_message.dart';
import '../providers/home_goal_providers.dart';
import '../providers/home_providers.dart';

/// Thẻ "Mục tiêu hôm nay" (Home L02 — P10-3b).
///
/// Ẩn thẻ khi hồ sơ chưa có (loading/lỗi/null) hoặc dailyGoal không hợp lệ
/// (≤ 0). Khi hồ sơ ĐÃ CÓ nhưng số từ hôm nay đang tải: HIỆN thẻ kèm spinner
/// nhỏ (không ẩn thẻ).
class HomeGoalCard extends ConsumerWidget {
  const HomeGoalCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).value;
    if (profile == null) return const SizedBox.shrink();
    if (profile.dailyGoal <= 0) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final goalAsync = ref.watch(homeTodayLearnedProvider);

    final Widget body;
    if (goalAsync.isLoading) {
      body = const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    } else if (goalAsync.hasError || (goalAsync.value?.hasError ?? false)) {
      body = _GoalInlineError(
        message: 'Không thể tải mục tiêu hôm nay.',
        onRetry: () => ref.invalidate(homeTodayLearnedProvider),
      );
    } else {
      final value = goalAsync.value!.value;
      final progress = DailyGoalProgress.of(
        learnedToday: value,
        dailyGoal: profile.dailyGoal,
      )!;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$value/${profile.dailyGoal}',
                key: const Key('homeGoalCount'),
                style: textTheme.headlineSmall,
              ),
              const SizedBox(width: 4),
              Text(
                'từ mới',
                style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppProgressBar(value: progress.fraction),
          if (progress.achieved) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.check_circle, size: 16, color: scheme.tertiary),
                const SizedBox(width: 6),
                Text(
                  'Đã đạt mục tiêu hôm nay',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ],
        ],
      );
    }

    return AppCard(
      key: const Key('homeGoalCard'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Mục tiêu hôm nay',
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          body,
        ],
      ),
    );
  }
}

/// Thẻ "Dự báo tiến độ" (Home L02 — P10-3b).
///
/// Bấm vào thẻ → mở màn Thống kê (/stats). Bấm Thử lại → invalidate CẢ
/// homeOverviewProvider (lỗi có thể do overview) lẫn homeForecastProvider.
class HomeForecastCard extends ConsumerWidget {
  const HomeForecastCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final forecastAsync = ref.watch(homeForecastProvider);

    final Widget body;
    if (forecastAsync.isLoading) {
      body = const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    } else if (forecastAsync.hasError || (forecastAsync.value?.hasError ?? false)) {
      body = _GoalInlineError(
        message: 'Không thể tải dự báo.',
        onRetry: () {
          ref.invalidate(homeOverviewProvider);
          ref.invalidate(homeForecastProvider);
        },
      );
    } else {
      body = Text(
        studyForecastMessage(forecastAsync.value!.forecast),
        style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      );
    }

    return AppCard(
      key: const Key('homeForecastCard'),
      padding: const EdgeInsets.all(20),
      onTap: () => context.push('/stats'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Dự báo tiến độ', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          body,
        ],
      ),
    );
  }
}

class _GoalInlineError extends StatelessWidget {
  const _GoalInlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Thử lại')),
      ],
    );
  }
}
