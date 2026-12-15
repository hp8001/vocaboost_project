import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/statistics_constants.dart';
import '../../../../core/router/navigation_utils.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_chip.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../learning/domain/word_progress_status.dart';
import '../../domain/weak_words.dart';
import '../providers/weak_words_providers.dart';

/// L17 — Màn 'Từ yếu' (route /weak). CHỈ ĐỂ XEM: không có nút Ôn tập ngay/
/// Ôn tập. Hàng chip là các KIỂU SẮP XẾP chọn một; danh sách luôn gồm MỌI
/// từ yếu, chỉ đổi thứ tự hiển thị.
class WeakWordsScreen extends ConsumerStatefulWidget {
  const WeakWordsScreen({super.key});

  @override
  ConsumerState<WeakWordsScreen> createState() => _WeakWordsScreenState();
}

class _WeakWordsScreenState extends ConsumerState<WeakWordsScreen> {
  WeakWordSort _sort = WeakWordSort.all;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final weakAsync = ref.watch(weakWordsProvider);
    final now = ref.watch(nowProvider)().toUtc();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Từ yếu',
              leading: IconButton(
                tooltip: 'Quay lại',
                key: const Key('weakWordsBackButton'),
                icon: const Icon(Icons.arrow_back),
                color: scheme.onSurfaceVariant,
                onPressed: () => popOrGo(context, '/home'),
              ),
              trailing: _countLabel(weakAsync, textTheme, scheme),
            ),
            _SortChips(
              selected: _sort,
              onSelected: (sort) => setState(() => _sort = sort),
            ),
            Expanded(
              child: weakAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => _ErrorView(
                  onRetry: () => ref.invalidate(weakWordsProvider),
                ),
                data: (result) {
                  if (result.hasError) {
                    return _ErrorView(
                      onRetry: () => ref.invalidate(weakWordsProvider),
                    );
                  }
                  if (result.items.isEmpty) {
                    return const _EmptyView();
                  }
                  final sorted = WeakWordSorter.sort(result.items, _sort);
                  return ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: sorted.length,
                    separatorBuilder: (context, index) => Container(
                      height: 1,
                      color: scheme.outlineVariant,
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    itemBuilder: (context, index) {
                      final item = sorted[index];
                      return InkWell(
                        onTap: () => context.push(
                          '/topics/${item.vocabulary.topicId}'
                          '/vocab/${item.vocabulary.id}',
                          extra: item.vocabulary,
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
                                        item.vocabulary.word,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodyLarge,
                                      ),
                                      Text(
                                        '${item.vocabulary.ipa} · '
                                        '${item.vocabulary.meaning}',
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
                                Flexible(
                                  child: _RightChip(
                                    item: item,
                                    sort: _sort,
                                    now: now,
                                  ),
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
          ],
        ),
      ),
    );
  }

  Widget? _countLabel(
    AsyncValue<WeakWordsResult> weakAsync,
    TextTheme textTheme,
    ColorScheme scheme,
  ) {
    final value = weakAsync.value;
    if (value == null || value.hasError || value.items.isEmpty) return null;
    return Text(
      '${value.items.length} từ',
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
    );
  }
}

class _SortChips extends StatelessWidget {
  const _SortChips({required this.selected, required this.onSelected});

  final WeakWordSort selected;
  final ValueChanged<WeakWordSort> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          for (final sort in WeakWordSort.values) ...[
            if (sort != WeakWordSort.all) const SizedBox(width: 8),
            AppChip(
              label: sort.label,
              selected: sort == selected,
              showCheckWhenSelected: sort == WeakWordSort.all,
              onTap: () => onSelected(sort),
            ),
          ],
        ],
      ),
    );
  }
}

class _RightChip extends StatelessWidget {
  const _RightChip({required this.item, required this.sort, required this.now});

  final WeakWordItem item;
  final WeakWordSort sort;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = switch (sort) {
      WeakWordSort.dueSoonest => isDue(item.progress, now)
          ? 'Đến hạn'
          : formatVietnamDate(item.progress.nextReviewDate),
      _ => 'Mức yếu ${_formatDifficulty(item.progress.difficulty)}',
    };

    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.warningContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.warning,
              ),
        ),
      ),
    );
  }

  /// Mức độ yếu: difficulty với số chữ số thập phân là hằng số
  /// ([StatisticsConstants.weakWordDifficultyDigits]), dấu phẩy.
  static String _formatDifficulty(double difficulty) => difficulty
      .toStringAsFixed(StatisticsConstants.weakWordDifficultyDigits)
      .replaceAll('.', ',');
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Bạn chưa có từ yếu nào. Cứ tiếp tục ôn tập nhé!',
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Không thể tải danh sách từ yếu.',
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
