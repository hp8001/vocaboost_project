import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/admin_stats_repository.dart';
import '../providers/admin_providers.dart';

/// A01 — Màn Quản trị (AdminHome) thật.
///
/// Ba thẻ số: tổng người dùng, tổng từ vựng (kể cả ẩn), hoạt động hôm nay
/// (lastStudyDate ≥ đầu ngày UTC+7). Mục 'Quản lý' gồm 3 lối vào:
/// Người dùng → /admin/users; Từ vựng / Chủ đề → SnackBar tạm (P12-2).
class AdminHomeScreen extends ConsumerStatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  ConsumerState<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends ConsumerState<AdminHomeScreen> {
  bool _signingOut = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Quản trị',
              trailing: IconButton(
                icon: const Icon(Icons.logout),
                tooltip: 'Đăng xuất',
                onPressed: _confirmSignOut,
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_signingOut) {
      return const Center(child: CircularProgressIndicator());
    }
    final overviewAsync = ref.watch(adminOverviewProvider);
    return overviewAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _ErrorView(
        onRetry: () => ref.invalidate(adminOverviewProvider),
      ),
      data: (overview) => RefreshIndicator(
        onRefresh: () => ref.read(adminOverviewProvider.notifier).refresh(),
        child: _OverviewList(
          overview: overview,
          onUserTap: () => context.push('/admin/users'),
          onVocabTap: _showDevelopingSnackBar,
          onTopicsTap: () => context.push('/admin/topics'),
        ),
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: const Text('Bạn sẽ cần đăng nhập lại để tiếp tục học.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _signingOut = true);
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      // Router tự đưa về màn đăng nhập khi authState → null.
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Không thể đăng xuất. Vui lòng thử lại.')),
        );
    }
  }

  void _showDevelopingSnackBar() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Tính năng đang phát triển.')),
      );
  }
}
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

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
              'Không thể tải dữ liệu.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewList extends StatelessWidget {
  const _OverviewList({
    required this.overview,
    required this.onUserTap,
    required this.onVocabTap,
    required this.onTopicsTap,
  });

  final AdminOverview overview;
  final VoidCallback onUserTap;
  final VoidCallback onVocabTap;
  final VoidCallback onTopicsTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        _StatCard(
          label: 'Tổng người dùng',
          value: overview.totalUsers,
          unit: 'người dùng',
        ),
        const SizedBox(height: 12),
        _StatCard(
          label: 'Tổng từ vựng',
          value: overview.totalVocabularies,
          unit: 'từ vựng',
        ),
        const SizedBox(height: 12),
        _StatCard(
          label: 'Hoạt động hôm nay',
          value: overview.activeToday,
          unit: 'người dùng',
        ),
        const SizedBox(height: 20),
        Text('Quản lý', style: textTheme.titleMedium),
        const SizedBox(height: 8),
        _AdminRow(
          icon: Icons.group_outlined,
          title: 'Người dùng',
          subtitle: 'Xem, tìm kiếm, khóa/mở tài khoản',
          onTap: onUserTap,
        ),
        _AdminRow(
          icon: Icons.menu_book_outlined,
          title: 'Từ vựng',
          subtitle: 'Thêm, sửa, xóa, lọc theo chủ đề',
          onTap: onVocabTap,
        ),
        _AdminRow(
          icon: Icons.category_outlined,
          title: 'Chủ đề',
          subtitle: 'Thêm, sửa, xóa, ẩn/hiện',
          onTap: onTopicsTap,
        ),
      ],
    );
  }
}
class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.unit});

  final String label;
  final int value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$value', style: textTheme.headlineMedium),
              const SizedBox(width: 4),
              Text(
                unit,
                style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdminRow extends StatelessWidget {
  const _AdminRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: scheme.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 24, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}


