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
import '../../../vocabulary/domain/vocabulary.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../domain/session_summary.dart';
import '../providers/learning_providers.dart';

/// L04 — Học từ mới bằng thẻ lật (route /learn/:topicId).
///
/// TTS khởi tạo an toàn (lười, trong initState) và dừng khi rời màn hình
/// (cùng mẫu VocabDetailScreen).
class FlashcardScreen extends ConsumerStatefulWidget {
  const FlashcardScreen({super.key, required this.topicId});

  final String topicId;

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
    if (!mounted) return;
    popOrGo(context, fallbackPath);
  }

  void _handleBack() {
    ref.read(learningControllerProvider(widget.topicId).notifier).exitEarly();
    if (!mounted) return;
    _leave(fallbackPath: '/topics/${widget.topicId}');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final topicAsync = ref.watch(topicByIdProvider(widget.topicId));
    final learningAsync = ref.watch(learningControllerProvider(widget.topicId));
    final title = topicAsync.value?.nameVi ?? 'Từ vựng';
    final active = learningAsync.value;
    final counter = active is LearningActive
        ? Text('${active.index + 1}/${active.total}')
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
                    onRetry: () => ref.invalidate(
                      learningControllerProvider(widget.topicId),
                    ),
                  ),
                  data: (learning) => switch (learning) {
                    LearningLoading() =>
                      const Center(child: CircularProgressIndicator()),
                    LearningError(:final error) => _ErrorView(
                        message: error is OfflineDataUnavailableException
                            ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
                            : 'Không thể tải phiên học.',
                        onRetry: () => ref.invalidate(
                          learningControllerProvider(widget.topicId),
                        ),
                      ),
                    LearningEmpty() => _EmptyView(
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
                        .read(learningControllerProvider(widget.topicId).notifier)
                        .flipCard(),
                    front: _buildFront(vocab),
                    back: _buildBack(vocab),
                  ),
                ),
                if (state.isFlipped) ...[
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: _RatingButtons(
                      onRate: (rating) => ref
                          .read(learningControllerProvider(widget.topicId).notifier)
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

  Widget _buildFront(Vocabulary vocab) {
    final theme = Theme.of(context);
    return AppCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      children: [
                        const SizedBox(height: 16),
                        Text(
                          vocab.word,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        _SpeakerButton(
                          playing: _playing,
                          onTap: () => _toggleSpeak(vocab.word),
                        ),
                      ],
                    ),
                    Text(
                      'Chạm để lật thẻ',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBack(Vocabulary vocab) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(vocab.word, style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        Text(
                          vocab.ipa,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _partOfSpeechLabel(vocab.partOfSpeech),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(vocab.meaning, style: theme.textTheme.bodyLarge),
                        const SizedBox(height: 16),
                        Container(height: 1, color: scheme.outlineVariant),
                        const SizedBox(height: 16),
                        Text(
                          vocab.exampleEn,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          vocab.exampleVi,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _SpeakerButton(
                        playing: _playing,
                        onTap: () => _toggleSpeak(vocab.word),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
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

class _RatingButtons extends StatelessWidget {
  const _RatingButtons({required this.onRate});

  final ValueChanged<int> onRate;

  static const List<(String, int)> _options = [
    ('Học lại', 1),
    ('Khó', 2),
    ('Tốt', 3),
    ('Dễ', 4),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (label, rating) in _options) ...[
          if (rating > 1) const SizedBox(width: 8),
          Expanded(
            child: AppButton(
              label: label,
              variant: AppButtonVariant.outlined,
              horizontalPadding: 8,
              onPressed: () => onRate(rating),
            ),
          ),
        ],
      ],
    );
  }
}

class _SpeakerButton extends StatelessWidget {
  const _SpeakerButton({required this.playing, required this.onTap});

  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          child: Icon(
            Icons.volume_up_outlined,
            size: 24,
            color: playing ? scheme.primary : scheme.onSurfaceVariant,
          ),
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
  const _EmptyView({required this.onBack});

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
              'Bạn đã học hết từ mới trong chủ đề này.',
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

String _partOfSpeechLabel(String pos) => switch (pos) {
      'n' => 'danh từ',
      'v' => 'động từ',
      'adj' => 'tính từ',
      'adv' => 'trạng từ',
      _ => pos,
    };

