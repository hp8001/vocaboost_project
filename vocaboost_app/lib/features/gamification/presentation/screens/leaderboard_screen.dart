import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/clock.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../domain/leaderboard_board_builder.dart';
import '../providers/leaderboard_providers.dart';

/// L08 — Màn Xếp hạng (chỉ đọc collection công khai `leaderboard`).
///
/// Hiển thị Top 20 theo XP tuần + hàng riêng của mình (nếu ngoài top), kèm
/// ghi chú "Cập nhật định kỳ" theo plan xp_gamification.leaderboard.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  /// Ghi chú theo plan v33 > xp_gamification.leaderboard.update_latency.
  static const note =
      'Bảng xếp hạng được cập nhật định kỳ, có thể chậm khoảng 30–60 phút so với điểm của bạn.';

  /// Định dạng XP theo chuẩn tiếng Việt: phân tách hàng nghìn bằng dấu chấm
  /// (vd 1240 → "1.240", 980 → "980").
  static String formatXp(int xp) {
    final s = xp.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write('.');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  static Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(leaderboardProvider);
    try {
      await ref.read(leaderboardProvider.future);
    } catch (_) {
      // Best-effort: lỗi được hiển thị ở view.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataAsync = ref.watch(leaderboardProvider);
    final weekLabel = formatVietnamWeekLabel(ref.watch(nowProvider)());
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppTopBar(title: 'Xếp hạng'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _refresh(ref),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  children: [
                    _WeekChip(label: weekLabel),
                    const SizedBox(height: 12),
                    Text(
                      'Top 20 theo XP trong tuần',
                      style: textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    ..._buildBody(context, ref, dataAsync),
                    const SizedBox(height: 24),
                    Text(
                      note,
                      style: textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
            const _LeaderboardBottomNav(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<LeaderboardData> dataAsync,
  ) {
    if (dataAsync.isLoading) {
      return const [
        SizedBox(
          height: 240,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    final failed = dataAsync.hasError || (dataAsync.value?.hasError ?? false);
    if (failed) {
      return [
        _ErrorView(onRetry: () => ref.invalidate(leaderboardProvider)),
      ];
    }

    final data = dataAsync.value ?? LeaderboardData.empty;
    if (data.board.isEmpty) {
      return const [_EmptyView()];
    }

    return [
      for (final row in data.board.rows) _LeaderboardRowTile(row: row),
      if (data.board.outsideRow != null) ...[
        const Divider(),
        const SizedBox(height: 8),
        _LeaderboardRowTile(row: data.board.outsideRow!, isOutside: true),
      ],
    ];
  }
}

class _WeekChip extends StatelessWidget {
  const _WeekChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _AvatarCircle extends StatelessWidget {
  const _AvatarCircle();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.person,
        size: 20,
        color: scheme.onPrimaryContainer,
      ),
    );
  }
}

class _LeaderboardRowTile extends StatelessWidget {
  const _LeaderboardRowTile({required this.row, this.isOutside = false});

  final LeaderboardRow row;
  final bool isOutside;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final entry = row.entry;

    final background = row.isMe ? scheme.primaryContainer : scheme.surface;
    final border = row.isMe ? scheme.primary : scheme.outlineVariant;

    if (isOutside) {
      // Hàng riêng khi ngoài top 20: không có số hạng, hiển thị "Bạn · n XP".
      return Container(
        key: const Key('leaderboardOutsideRow'),
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const _AvatarCircle(),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Bạn · ${LeaderboardScreen.formatXp(entry.weeklyXP)} XP',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      key: Key('leaderboardRow_${entry.uid}'),
      height: 56,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${row.rank}',
              style: textTheme.bodyLarge,
            ),
          ),
          const SizedBox(width: 12),
          const _AvatarCircle(),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              entry.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyLarge,
            ),
          ),
          if (row.isMe) ...[
            const SizedBox(width: 6),
            Text(
              'Bạn',
              style: textTheme.labelSmall?.copyWith(color: scheme.onPrimaryContainer),
            ),
          ],
          const SizedBox(width: 12),
          Text(
            '${LeaderboardScreen.formatXp(entry.weeklyXP)} XP',
            style: textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Text(
          'Chưa có ai có điểm tuần này. Hãy học và ôn tập để lên bảng.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Text(
            'Không thể tải bảng xếp hạng.',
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
    );
  }
}

class _LeaderboardBottomNav extends StatelessWidget {
  const _LeaderboardBottomNav();

  @override
  Widget build(BuildContext context) {
    return AppBottomNav(
      items: kAppBottomNavItems,
      currentIndex: 3,
      onDestinationSelected: (index) {
        switch (index) {
          case 0:
            context.go('/home');
            break;
          case 1:
            context.go('/topics');
            break;
          case 2:
            context.push('/review');
            break;
          case 3:
            break; // đang ở Xếp hạng
          case 4:
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(content: Text('Tính năng đang phát triển.')),
              );
            break;
        }
      },
    );
  }
}

