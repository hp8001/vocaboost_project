import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_top_bar.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../providers/admin_topic_providers.dart';
import '../providers/admin_vocab_providers.dart';

/// A03 — Màn Danh sách từ vựng (admin): lọc theo chủ đề qua chip/bottom sheet,
/// Switch ẩn/hiện, FAB thêm mới, bấm dòng → sửa.
class AdminVocabScreen extends ConsumerStatefulWidget {
  const AdminVocabScreen({super.key});

  @override
  ConsumerState<AdminVocabScreen> createState() => _AdminVocabScreenState();
}

class _AdminVocabScreenState extends ConsumerState<AdminVocabScreen> {
  final Set<String> _busy = {};

  Future<void> _toggleActive(Vocabulary word, bool value) async {
    setState(() => _busy.add(word.id));
    final result = await ref
        .read(adminVocabProvider.notifier)
        .setActive(wordId: word.id, active: value);
    if (!mounted) return;
    setState(() => _busy.remove(word.id));
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    switch (result) {
      case AdminVocabToggleResult.success:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              value ? 'Đã hiện từ với học viên.' : 'Đã ẩn từ khỏi học viên.',
            ),
          ),
        );
      case AdminVocabToggleResult.timeout:
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa nhận được xác nhận từ máy chủ. '
              'Hãy kiểm tra kết nối rồi tải lại danh sách.',
            ),
          ),
        );
      case AdminVocabToggleResult.topicNotFound:
        messenger.showSnackBar(
          const SnackBar(content: Text('Chủ đề không tồn tại.')),
        );
        ref.invalidate(adminVocabProvider);
      case AdminVocabToggleResult.error:
        messenger.showSnackBar(
          const SnackBar(content: Text('Không thể cập nhật. Vui lòng thử lại.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final topicsAsync = ref.watch(adminTopicsProvider);
    final topics = topicsAsync.value;
    final showFab = topics != null && topics.isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Từ vựng',
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Quay lại',
                onPressed: () => context.go('/admin'),
              ),
            ),
            Expanded(child: _buildBody(topicsAsync)),
          ],
        ),
      ),
      floatingActionButton: showFab
          ? FloatingActionButton(
              onPressed: () {
                final topicId = ref.read(adminVocabProvider).value?.topicId;
                if (topicId != null) {
                  context.push('/admin/vocab/create/$topicId');
                }
              },
              tooltip: 'Thêm từ vựng',
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildBody(AsyncValue<List<Topic>> topicsAsync) {
    return topicsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _VocabErrorView(
        onRetry: () => ref.invalidate(adminTopicsProvider),
      ),
      data: (topics) {
        if (topics.isEmpty) {
          return const _VocabCenteredMessage(
            'Chưa có chủ đề. Hãy tạo chủ đề trước.',
          );
        }
        final state = ref.watch(adminVocabProvider);
        final selectedId = state.value?.topicId;
        final effectiveId =
            (selectedId != null && topics.any((t) => t.id == selectedId))
                ? selectedId
                : topics.first.id;
        final selectedTopic = _topicById(topics, effectiveId)!;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _TopicChip(
                  label: 'Chủ đề: ${selectedTopic.nameVi}',
                  onTap: () => _pickTopic(topics),
                ),
              ),
            ),
            Expanded(child: _buildWords()),
          ],
        );
      },
    );
  }

  Topic? _topicById(List<Topic> topics, String id) {
    for (final t in topics) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> _pickTopic(List<Topic> topics) async {
    final current = ref.read(adminVocabProvider).value?.topicId;
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final t in topics)
              ListTile(
                title: Text(t.nameVi),
                subtitle: Text(
                  t.isActive ? t.nameEn : '${t.nameEn} (ẩn)',
                ),
                trailing: t.id == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(context).pop(t.id),
              ),
          ],
        ),
      ),
    );
    if (selected != null) {
      await ref.read(adminVocabProvider.notifier).selectTopic(selected);
    }
  }

  Widget _buildWords() {
    final wordsAsync = ref.watch(adminVocabProvider);
    return wordsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _VocabErrorView(
        onRetry: () => ref.invalidate(adminVocabProvider),
      ),
      data: (state) => state.words.isEmpty
          ? const _VocabCenteredMessage('Chủ đề này chưa có từ vựng.')
          : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(adminVocabProvider);
                await ref.read(adminVocabProvider.future);
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: state.words.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (context, index) {
                  final word = state.words[index];
                  return _VocabRow(
                    vocabulary: word,
                    busy: _busy.contains(word.id),
                    onTap: () => context.push('/admin/vocab/edit/${word.id}'),
                    onToggle: (value) => _toggleActive(word, value),
                  );
                },
              ),
            ),
    );
  }
}

class _TopicChip extends StatelessWidget {
  const _TopicChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_drop_down,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VocabRow extends StatelessWidget {
  const _VocabRow({
    required this.vocabulary,
    required this.busy,
    required this.onTap,
    required this.onToggle,
  });

  final Vocabulary vocabulary;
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vocabulary.word,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${vocabulary.ipa} · ${vocabulary.meaning}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              value: vocabulary.isActive,
              onChanged: busy ? null : onToggle,
            ),
          ],
        ),
      ),
    );
  }
}

class _VocabCenteredMessage extends StatelessWidget {
  const _VocabCenteredMessage(this.message);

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

class _VocabErrorView extends StatelessWidget {
  const _VocabErrorView({required this.onRetry});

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
              'Không thể tải danh sách từ vựng.',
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


