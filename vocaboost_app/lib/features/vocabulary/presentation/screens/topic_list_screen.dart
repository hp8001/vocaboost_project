import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../learning/domain/topic_mastery.dart';
import '../../../learning/presentation/providers/learning_providers.dart';
import '../../domain/offline_data_policy.dart';
import '../../domain/topic.dart';
import '../providers/vocabulary_providers.dart';

/// L03 — Danh sách chủ đề (grid 2 cột + bottom nav "Chủ đề" active).
/// % hoàn thành = số từ Thuần thục / topic.totalWords (xem TopicMastery).
class TopicListScreen extends ConsumerWidget {
  const TopicListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topicsAsync = ref.watch(topicListProvider);
    final masteryAsync = ref.watch(topicMasteryProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppTopBar(title: 'Chủ đề'),
            if (masteryAsync.hasError)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  'Chưa thể tải tiến độ học.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            Expanded(
              child: topicsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => _ErrorView(
                  message: error is OfflineDataUnavailableException
                      ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
                      : 'Không thể tải chủ đề.',
                  onRetry: () => ref.invalidate(topicListProvider),
                ),
                data: (topics) => topics.isEmpty
                    ? const _EmptyView()
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 32,
                          // Chiều cao ô cố định để tránh overflow trên màn hẹp
                          // (nội dung thẻ cần ~144px; dùng 156 để có lề an toàn).
                          mainAxisExtent: 156,
                        ),
                        itemCount: topics.length,
                        itemBuilder: (context, index) {
                          final topic = topics[index];
                          final mastered = masteryAsync.value?[topic.id] ?? 0;
                          return _TopicCard(
                            topic: topic,
                            percent: TopicMastery.masteryPercent(
                              mastered: mastered,
                              total: topic.totalWords,
                            ),
                            showPercent: !masteryAsync.hasError,
                            onTap: () => context.push(
                              '/topics/${topic.id}',
                              extra: topic,
                            ),
                          );
                        },
                      ),
              ),
            ),
            const _TopicBottomNav(),
          ],
        ),
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({
    required this.topic,
    required this.percent,
    required this.showPercent,
    required this.onTap,
  });

  final Topic topic;
  final int percent;
  final bool showPercent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(topic.icon, style: const TextStyle(fontSize: 14)),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: Text(
              topic.nameVi,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: 8),
          if (showPercent) ...[
            Text(
              '$percent% hoàn thành',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            AppProgressBar(value: percent / 100),
          ],
        ],
      ),
    );
  }
}

class _TopicBottomNav extends StatelessWidget {
  const _TopicBottomNav();

  static const items = [
    AppBottomNavItem(
      label: 'Trang chủ',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
    ),
    AppBottomNavItem(
      label: 'Chủ đề',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view,
    ),
    AppBottomNavItem(label: 'Ôn tập', icon: Icons.autorenew),
    AppBottomNavItem(
      label: 'Xếp hạng',
      icon: Icons.emoji_events_outlined,
      selectedIcon: Icons.emoji_events,
    ),
    AppBottomNavItem(
      label: 'Hồ sơ',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return AppBottomNav(
      items: items,
      currentIndex: 1,
      onDestinationSelected: (index) {
        if (index == 0) {
          context.go('/home');
          return;
        }
        if (index == 2) {
          context.push('/review');
          return;
        }
        if (index == 1) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Tính năng đang phát triển.')),
          );
      },
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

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
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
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

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        'Chưa có chủ đề nào.',
        style: theme.textTheme.bodyMedium
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

