import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/navigation_utils.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../learning/domain/topic_mastery.dart';
import '../../../learning/domain/word_progress.dart';
import '../../../learning/domain/word_progress_status.dart';
import '../../../learning/presentation/providers/learning_providers.dart';
import '../../domain/offline_data_policy.dart';
import '../../domain/vocabulary.dart';
import '../providers/vocabulary_providers.dart';

/// Trạng thái lọc chip trên màn L13.
enum VocabFilter { all, newWord, due, review, mastered }

extension VocabFilterX on VocabFilter {
  String get label => switch (this) {
        VocabFilter.all => 'Tất cả',
        VocabFilter.newWord => 'Mới',
        VocabFilter.due => 'Đến hạn',
        VocabFilter.review => 'Ôn lại',
        VocabFilter.mastered => 'Thuần thục',
      };
}

StatusChipType statusChipType(WordProgressStatus status) => switch (status) {
      WordProgressStatus.newWord => StatusChipType.neutral,
      WordProgressStatus.learning => StatusChipType.primaryContainer,
      WordProgressStatus.review => StatusChipType.warning,
      WordProgressStatus.mastered => StatusChipType.success,
    };

/// L13 — Danh sách từ trong một chủ đề, nối tiến độ word_progress.
class VocabListScreen extends ConsumerStatefulWidget {
  const VocabListScreen({super.key, required this.topicId});

  final String topicId;

  @override
  ConsumerState<VocabListScreen> createState() => _VocabListScreenState();
}

class _VocabListScreenState extends ConsumerState<VocabListScreen> {
  VocabFilter _filter = VocabFilter.all;

  List<Vocabulary> _applyFilter(
    List<Vocabulary> all,
    Map<String, WordProgress> progress,
    DateTime now,
  ) {
    return switch (_filter) {
      VocabFilter.all => all,
      VocabFilter.newWord => all
          .where(
            (v) =>
                WordProgressClassifier.classify(progress[v.id]) ==
                WordProgressStatus.newWord,
          )
          .toList(),
      VocabFilter.due =>
        all.where((v) => isDue(progress[v.id], now)).toList(),
      VocabFilter.review => all
          .where(
            (v) =>
                WordProgressClassifier.classify(progress[v.id]) ==
                WordProgressStatus.review,
          )
          .toList(),
      VocabFilter.mastered => all
          .where(
            (v) =>
                WordProgressClassifier.classify(progress[v.id]) ==
                WordProgressStatus.mastered,
          )
          .toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final topicAsync = ref.watch(topicByIdProvider(widget.topicId));
    final vocabAsync = ref.watch(vocabListProvider(widget.topicId));
    final progressAsync = ref.watch(progressByTopicProvider(widget.topicId));
    final now = ref.watch(nowProvider)().toUtc();

    final title = topicAsync.value?.nameVi ?? 'Từ vựng';
    final total = topicAsync.value?.totalWords ?? vocabAsync.value?.length ?? 0;
    final trailing = total > 0
        ? Text(
            '$total từ',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          )
        : const SizedBox.shrink();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: title,
              leading: IconButton(
                tooltip: 'Quay lại',
                icon: const Icon(Icons.arrow_back),
                color: scheme.onSurfaceVariant,
                onPressed: () => popOrGo(context, '/topics'),
              ),
              trailing: trailing,
            ),
            _FilterChips(
              selected: _filter,
              onSelected: (filter) => setState(() => _filter = filter),
            ),
            if (progressAsync.hasError)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  'Chưa thể tải tiến độ học.',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _ProgressSummaryCard(
                  total: total,
                  vocabularies: vocabAsync.value,
                  progress: progressAsync.value ?? const {},
                ),
              ),
            Expanded(
              child: vocabAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => _ErrorView(
                  message: error is OfflineDataUnavailableException
                      ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
                      : 'Không thể tải danh sách từ.',
                  onRetry: () =>
                      ref.invalidate(vocabListProvider(widget.topicId)),
                ),
                data: (vocabularies) {
                  final filtered = _applyFilter(
                    vocabularies,
                    progressAsync.value ?? const {},
                    now,
                  );
                  if (filtered.isEmpty) {
                    return _EmptyView(
                      message: vocabularies.isEmpty
                          ? 'Chủ đề này chưa có từ.'
                          : 'Không có từ nào khớp bộ lọc.',
                    );
                  }
                  return ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) => Container(
                      height: 1,
                      color: scheme.outlineVariant,
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    itemBuilder: (context, index) {
                      final vocabulary = filtered[index];
                      final status = WordProgressClassifier.classify(
                        (progressAsync.value ?? const {})[vocabulary.id],
                      );
                      return InkWell(
                        onTap: () => context.push(
                          '/topics/${widget.topicId}/vocab/${vocabulary.id}',
                          extra: vocabulary,
                        ),
                        child: SizedBox(
                          height: 72,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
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
                                StatusChip(
                                  type: statusChipType(status),
                                  label: status.label,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            if (vocabAsync.hasValue && (vocabAsync.value?.isNotEmpty ?? false))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: AppButton(
                  label: 'Học chủ đề này',
                  expanded: true,
                  onPressed: () => context.push('/learn/${widget.topicId}'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onSelected});

  final VocabFilter selected;
  final ValueChanged<VocabFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          for (final filter in VocabFilter.values) ...[
            if (filter != VocabFilter.all) const SizedBox(width: 8),
            AppChip(
              label: filter.label,
              selected: filter == selected,
              showCheckWhenSelected: filter == VocabFilter.all,
              onTap: () => onSelected(filter),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressSummaryCard extends StatelessWidget {
  const _ProgressSummaryCard({
    required this.total,
    required this.vocabularies,
    required this.progress,
  });

  final int total;
  final List<Vocabulary>? vocabularies;
  final Map<String, WordProgress> progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final words = vocabularies ?? const <Vocabulary>[];
    final mastered = words
        .where(
          (v) =>
              WordProgressClassifier.classify(progress[v.id]) ==
              WordProgressStatus.mastered,
        )
        .length;
    final percent =
        TopicMastery.masteryPercent(mastered: mastered, total: total);

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          // Dùng Wrap thay Row để không tràn phải ở cỡ chữ lớn: khi hết chỗ,
          // chữ '% hoàn thành' xuống dòng (runSpacing 4) thay vì overflow; khi
          // cùng hàng, spacing 12 đảm bảo hai chữ không bao giờ dính nhau.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Đã thuần thục $mastered/$total từ',
                style: textTheme.bodyMedium,
              ),
              Text(
                '$percent% hoàn thành',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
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
  const _EmptyView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

