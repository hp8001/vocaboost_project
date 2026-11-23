import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/navigation_utils.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../vocabulary/domain/offline_data_policy.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../domain/session_summary.dart';
import '../providers/review_providers.dart';
import '../providers/learning_providers.dart';
import '../widgets/vocab_cards.dart';

/// L05 — Ôn tập từ đến hạn theo FSRS (route /review).
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  late final TtsService _tts;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _tts = ref.read(ttsServiceProvider);
    _tts.onCompleted(() {
      if (mounted) setState(() => _playing = false);
    });
    _tts.onError((_) {
      if (mounted) setState(() => _playing = false);
    });
    unawaited(_tts.initialize());
  }

  @override
  void dispose() {
    unawaited(_tts.stop());
    super.dispose();
  }

  Future<void> _toggleSpeak(String word) async {
    if (_playing) {
      await _tts.stop();
      if (mounted) setState(() => _playing = false);
    } else {
      await _tts.speak(word);
      if (mounted) setState(() => _playing = true);
    }
  }

  ReviewController get _controller =>
      ref.read(reviewControllerProvider.notifier);

  void _handleBack() {
    _controller.exitEarly();
    ref.invalidate(topicMasteryProvider);
    if (!mounted) return;
    popOrGo(context, '/home');
  }

  void _leaveHome() {
    ref.invalidate(topicMasteryProvider);
    if (!mounted) return;
    popOrGo(context, '/home');
  }
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reviewAsync = ref.watch(reviewControllerProvider);
    final state = reviewAsync.value;

    Widget? trailing;
    if (state is ReviewActive) {
      trailing = Text('Còn ${state.total - state.index} từ');
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AppTopBar(
                title: 'Ôn tập',
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back),
                  color: scheme.onSurfaceVariant,
                  onPressed: _handleBack,
                ),
                trailing: trailing,
              ),
              Expanded(
                child: _buildBody(state),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(ReviewState? state) {
    if (state == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return switch (state) {
      ReviewLoading() => const Center(child: CircularProgressIndicator()),
      ReviewError(:final error) => _ErrorView(
          message: error is OfflineDataUnavailableException
              ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
              : error is StateError
                  ? error.message
                  : 'Không thể tải từ ôn tập.',
          onRetry: () => ref.invalidate(reviewControllerProvider),
        ),
      ReviewEmpty() => _EmptyView(
          onLearnNew: () => context.go('/topics'),
        ),
      ReviewCompleted(:final summary) => _CompletedView(
          summary: summary,
          onDone: _leaveHome,
        ),
      ReviewActive() => _buildActive(state),
    };
  }
  Widget _buildActive(ReviewActive active) {
    final card = active.current;
    final rated = active.rated.contains(card.vocab.id);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppProgressBar(
            value: active.total == 0 ? 0 : active.rated.length / active.total,
          ),
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: rated ? null : () => _controller.flipCard(),
            child: SizedBox(
              width: double.infinity,
              height: 360,
              child: active.isFlipped
                  ? VocabCardBack(
                      vocab: card.vocab,
                      isSpeaking: _playing,
                      onSpeak: () => _toggleSpeak(card.vocab.word),
                    )
                  : VocabCardFront(
                      vocab: card.vocab,
                      isSpeaking: _playing,
                      onSpeak: () => _toggleSpeak(card.vocab.word),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          if (rated)
            Column(
              children: [
                _NextReviewRow(
                  dateText: formatVietnamDate(active.ratedProgress!.nextReviewDate),
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Tiếp tục',
                  expanded: true,
                  onPressed: () => _controller.continueNext(),
                ),
              ],
            )
          else if (active.isFlipped)
            RatingButtons(onRate: (rating) => _controller.rate(rating)),
        ],
      ),
    );
  }
}

class _NextReviewRow extends StatelessWidget {
  const _NextReviewRow({required this.dateText});

  final String dateText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
        color: theme.colorScheme.surface,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Ôn tiếp: $dateText',
              style: theme.textTheme.bodyLarge,
            ),
          ),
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
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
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
  const _EmptyView({required this.onLearnNew});

  final VoidCallback onLearnNew;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.image_outlined,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Hết từ cần ôn hôm nay',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Quay lại vào ngày mai hoặc học thêm từ mới.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            AppButton(
              label: 'Học từ mới',
              onPressed: onLearnNew,
            ),
          ],
        ),
      ),
    );
  }
}

class _CompletedView extends StatelessWidget {
  const _CompletedView({required this.summary, required this.onDone});

  final SessionSummary summary;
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
            _SummaryRow(label: 'Từ đã ôn', value: '${summary.wordsStudied}'),
            _SummaryRow(label: 'Đúng', value: '${summary.correctCount}'),
            _SummaryRow(label: 'Sai', value: '${summary.incorrectCount}'),
            const SizedBox(height: 24),
            AppButton(
              label: 'Xong',
              onPressed: onDone,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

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
