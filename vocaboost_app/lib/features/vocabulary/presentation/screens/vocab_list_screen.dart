import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../domain/offline_data_policy.dart';
import '../providers/vocabulary_providers.dart';

/// L13 — Danh sách từ trong một chủ đề.
/// Chip lọc và chip trạng thái là placeholder (P5 chưa có dữ liệu FSRS).
class VocabListScreen extends ConsumerWidget {
  const VocabListScreen({super.key, required this.topicId});

  final String topicId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final topicAsync = ref.watch(topicByIdProvider(topicId));
    final vocabAsync = ref.watch(vocabListProvider(topicId));

    final title = topicAsync.value?.nameVi ?? 'Từ vựng';
    final total = topicAsync.value?.totalWords ?? vocabAsync.value?.length ?? 0;
    final trailing = total > 0 ? Text('$total từ') : const SizedBox.shrink();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: title,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                color: scheme.onSurfaceVariant,
                onPressed: () => context.pop(),
              ),
              trailing: trailing,
            ),
            const _FilterChips(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _ProgressSummaryCard(total: total),
            ),
            Expanded(
              child: vocabAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => _ErrorView(
                  message: error is OfflineDataUnavailableException
                      ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
                      : 'Không thể tải danh sách từ.',
                  onRetry: () => ref.invalidate(vocabListProvider(topicId)),
                ),
                data: (vocabularies) => vocabularies.isEmpty
                    ? const _EmptyView()
                    : ListView.separated(
                        padding: EdgeInsets.zero,
                        itemCount: vocabularies.length,
                        separatorBuilder: (context, index) => Container(
                          height: 1,
                          color: scheme.outlineVariant,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        itemBuilder: (context, index) {
                          final vocabulary = vocabularies[index];
                          return InkWell(
                            onTap: () => context.push(
                              '/topics/$topicId/vocab/${vocabulary.id}',
                              extra: vocabulary,
                            ),
                            child: SizedBox(
                              height: 72,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            vocabulary.word,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodyLarge,
                                          ),
                                          Text(
                                            '${vocabulary.ipa} · ${vocabulary.meaning}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodyMedium?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    AppChip(
                                      label: 'Mới',
                                      selected: true,
                                      selectedColor: scheme.surfaceContainerHigh,
                                      selectedForegroundColor:
                                          scheme.onSurfaceVariant,
                                      showCheckWhenSelected: false,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            if (vocabAsync.hasValue && (vocabAsync.value?.isNotEmpty ?? false))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: AppButton(
                  label: 'Học chủ đề này',
                  expanded: true,
                  onPressed: () => context.push('/learn/$topicId'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          const AppChip(label: 'Tất cả', selected: true),
          const SizedBox(width: 8),
          const AppChip(label: 'Mới'),
          const SizedBox(width: 8),
          const AppChip(label: 'Đang học'),
          const SizedBox(width: 8),
          const AppChip(label: 'Ôn lại'),
          const SizedBox(width: 8),
          const AppChip(label: 'Thuần thục'),
        ],
      ),
    );
  }
}

class _ProgressSummaryCard extends StatelessWidget {
  const _ProgressSummaryCard({required this.total});

  final int total;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    const mastered = 0;
    const percent = 0;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Đã thuần thục $mastered/$total từ', style: textTheme.bodyMedium),
              Text(
                '$percent% hoàn thành',
                style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AppProgressBar(value: percent / 100),
        ],
      ),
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
        'Chủ đề này chưa có từ.',
        style: theme.textTheme.bodyMedium
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

