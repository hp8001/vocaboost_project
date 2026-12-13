import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_top_bar.dart';
import '../../../vocabulary/domain/topic.dart';
import '../providers/admin_providers.dart';
import '../providers/admin_topic_providers.dart';

/// A04 — Màn Danh sách chủ đề (admin): emoji, tên, thứ tự, Switch ẩn/hiện,
/// FAB thêm mới, bấm dòng → sửa.
class AdminTopicsScreen extends ConsumerStatefulWidget {
  const AdminTopicsScreen({super.key});

  @override
  ConsumerState<AdminTopicsScreen> createState() => _AdminTopicsScreenState();
}

class _AdminTopicsScreenState extends ConsumerState<AdminTopicsScreen> {
  final Set<String> _busy = {};

  Future<void> _toggleActive(Topic topic, bool value) async {
    setState(() => _busy.add(topic.id));
    final result = await ref.read(adminTopicsProvider.notifier).setActive(
          topicId: topic.id,
          active: value,
        );
    if (!mounted) return;
    setState(() => _busy.remove(topic.id));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            switch (result) {
              AdminToggleResult.success => value
                  ? 'Đã hiện chủ đề với học viên.'
                  : 'Đã ẩn chủ đề khỏi học viên.',
              AdminToggleResult.timeout => 'Chưa nhận được xác nhận từ máy chủ. '
                  'Hãy kiểm tra kết nối rồi tải lại danh sách.',
              AdminToggleResult.error => 'Không thể cập nhật. Vui lòng thử lại.',
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Chủ đề',
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Quay lại',
                onPressed: () => context.go('/admin'),
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/admin/topics/create'),
        tooltip: 'Thêm chủ đề',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildBody() {
    final topicsAsync = ref.watch(adminTopicsProvider);
    return topicsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _TopicsErrorView(
        onRetry: () => ref.invalidate(adminTopicsProvider),
      ),
      data: (topics) => topics.isEmpty
          ? const _TopicsCenteredMessage('Chưa có chủ đề.')
          : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(adminTopicsProvider);
                await ref.read(adminTopicsProvider.future);
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: topics.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 80, endIndent: 16),
                itemBuilder: (context, index) {
                  final topic = topics[index];
                  return _TopicRow(
                    topic: topic,
                    busy: _busy.contains(topic.id),
                    onTap: () =>
                        context.push('/admin/topics/edit/${topic.id}'),
                    onToggle: (value) => _toggleActive(topic, value),
                  );
                },
              ),
            ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    required this.topic,
    required this.busy,
    required this.onTap,
    required this.onToggle,
  });

  final Topic topic;
  final bool busy;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(topic.icon, style: const TextStyle(fontSize: 24)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topic.nameVi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${topic.nameEn} · thứ tự ${topic.order}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(value: topic.isActive, onChanged: busy ? null : onToggle),
          ],
        ),
      ),
    );
  }
}

class _TopicsCenteredMessage extends StatelessWidget {
  const _TopicsCenteredMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _TopicsErrorView extends StatelessWidget {
  const _TopicsErrorView({required this.onRetry});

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
              'Không thể tải danh sách chủ đề.',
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

