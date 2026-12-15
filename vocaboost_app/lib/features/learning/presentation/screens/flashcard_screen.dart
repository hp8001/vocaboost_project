import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/router/navigation_utils.dart';

import '../../../../core/services/tts_service.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../vocabulary/domain/offline_data_policy.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../domain/session_summary.dart';
import '../providers/learning_providers.dart';
import '../widgets/vocab_cards.dart';

/// L04 — Học từ mới bằng thẻ lật (route /learn/:topicId).
///
/// TTS khởi tạo an toàn (lười, trong initState) và dừng khi rời màn hình
/// (cùng mẫu VocabDetailScreen).
class FlashcardScreen extends ConsumerStatefulWidget {
  const FlashcardScreen({super.key, required this.topicId, this.wordId});

  final String topicId;

  /// Khi khác null: phiên học riêng đúng từ này
  /// (route /learn/:topicId/word/:wordId).
  final String? wordId;

  @override
  ConsumerState<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends ConsumerState<FlashcardScreen> {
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

  /// Provider controller cho phiên hiện tại: chủ đề (mặc định) hoặc một từ.
  AsyncNotifierProvider<LearningController, LearningState> get _controllerProvider =>
      widget.wordId == null
          ? learningControllerProvider(widget.topicId)
          : learningWordControllerProvider(
              (topicId: widget.topicId, wordId: widget.wordId!),
            );

  Future<void> _toggleSpeak(String word) async {
    if (_playing) {
      await _tts.stop();
      if (mounted) setState(() => _playing = false);
    } else {
      await _tts.speak(word);
      if (mounted) setState(() => _playing = true);
    }
  }

  /// Thoát khỏi màn học: làm mới tiến độ cho L13 TRƯỚC khi điều hướng,
  /// rồi pop (nếu có trang dưới) hoặc fallback go về [fallbackPath].
  void _leave({required String fallbackPath}) {
    ref.invalidate(progressByTopicProvider(widget.topicId));
    ref.invalidate(topicMasteryProvider);
    if (!mounted) return;
    popOrGo(context, fallbackPath);
  }

  void _handleBack() {
    ref.read(_controllerProvider.notifier).exitEarly();
    if (!mounted) return;
    _leave(fallbackPath: '/topics/${widget.topicId}');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final topicAsync = ref.watch(topicByIdProvider(widget.topicId));
    final learningAsync = ref.watch(_controllerProvider);
    final title = topicAsync.value?.nameVi ?? 'Từ vựng';
    final active = learningAsync.value;
    final counter = active is LearningActive
        ? Text(
            '${active.index + 1}/${active.total}',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          )
        : null;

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
                title: title,
                leading: IconButton(
                  tooltip: 'Quay lại',
                  icon: const Icon(Icons.arrow_back),
                  color: scheme.onSurfaceVariant,
                  onPressed: _handleBack,
                ),
                trailing: counter,
              ),
              Expanded(
                child: learningAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (error, stackTrace) => _ErrorView(
                    message: error is OfflineDataUnavailableException
                        ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
                        : 'Không thể tải phiên học.',
                    onRetry: () => ref.invalidate(_controllerProvider),
                  ),
                  data: (learning) => switch (learning) {
                    LearningLoading() =>
                      const Center(child: CircularProgressIndicator()),
                    LearningError(:final error) => _ErrorView(
                        message: error is OfflineDataUnavailableException
                            ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
                            : 'Không thể tải phiên học.',
                        onRetry: () => ref.invalidate(_controllerProvider),
                      ),
                    LearningEmpty() => _EmptyView(
                        message: widget.wordId == null
                            ? 'Bạn đã học hết từ mới trong chủ đề này.'
                            : 'Từ này đã được học hoặc không còn khả dụng.',
                        onBack: () => _leave(
                          fallbackPath: '/topics/${widget.topicId}',
                        ),
                      ),
                    LearningActive() => _buildActive(learning),
                    LearningCompleted(:final summary) => _buildCompleted(summary),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildActive(LearningActive state) {
    final vocab = state.current;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: AppProgressBar(value: state.progress),
        ),
        const SizedBox(height: 16),
        // Thẻ cao CỐ ĐỊNH 360 (wireframe L04), phần còn lại để trống; nội dung
        // cuộn được để không bao giờ overflow trên màn thấp hoặc chữ lớn.
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 360,
                  child: _FlipCard(
                    isFlipped: state.isFlipped,
                    onTap: () => ref
                        .read(_controllerProvider.notifier)
                        .flipCard(),
                    front: VocabCardFront(vocab: vocab, isSpeaking: _playing, onSpeak: () => _toggleSpeak(vocab.word)),
                    back: VocabCardBack(vocab: vocab, isSpeaking: _playing, onSpeak: () => _toggleSpeak(vocab.word)),
                  ),
                ),
                if (state.isFlipped) ...[
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: RatingButtons(
                      onRate: (rating) => ref
                          .read(_controllerProvider.notifier)
                          .rate(rating),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompleted(SessionSummary summary) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: AppCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Hoàn thành phiên học', style: theme.textTheme.titleLarge),
              const SizedBox(height: 16),
              _SummaryRow(label: 'Từ đã học', value: '${summary.wordsStudied}'),
              const SizedBox(height: 8),
              _SummaryRow(label: 'Trả lời đúng', value: '${summary.correctCount}'),
              const SizedBox(height: 8),
              _SummaryRow(label: 'Trả lời sai', value: '${summary.incorrectCount}'),
              const SizedBox(height: 24),
              AppButton(
                label: 'Xong',
                expanded: true,
                onPressed: () =>
                    _leave(fallbackPath: '/topics/${widget.topicId}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thẻ học — đổi mặt TRỰC TIẾP (không animation xoay: user quyết định bỏ
/// hiệu ứng flip để tránh chữ bị ngược như soi gương khi chạm nút loa).
class _FlipCard extends StatelessWidget {
  const _FlipCard({
    required this.front,
    required this.back,
    required this.isFlipped,
    required this.onTap,
  });

  final Widget front;
  final Widget back;
  final bool isFlipped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: isFlipped ? back : front,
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
    return Row(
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
  const _EmptyView({required this.message, required this.onBack});

  final String message;
  final VoidCallback onBack;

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
              label: 'Quay lại',
              variant: AppButtonVariant.outlined,
              onPressed: onBack,
            ),
          ],
        ),
      ),
    );
  }
}
