import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/navigation_utils.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../vocabulary/domain/offline_data_policy.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../domain/quiz_engine.dart';
import '../providers/learning_providers.dart';
import '../providers/quiz_providers.dart';
import '../widgets/session_completed_view.dart';

/// L14 — Màn Trắc nghiệm (route /quiz/mc). AppTopBar (X, "Trắc nghiệm",
/// "n/N") + thanh tiến độ + thẻ câu hỏi + 4 đáp án + phản hồi đúng/sai.
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key, required this.mode});

  final QuizMode mode;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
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

  QuizController get _controller =>
      ref.read(quizControllerProvider(widget.mode).notifier);

  /// Chỉ invalidate topicMastery khi có ≥ 1 tiến độ được lưu (P7b-1 điểm 8).
  void _invalidateMasteryIfSaved() {
    if (_controller.anyProgressSaved) {
      ref.invalidate(topicMasteryProvider);
    }
  }

  void _handleBack() {
    _controller.exitEarly();
    _invalidateMasteryIfSaved();
    if (!mounted) return;
    popOrGo(context, '/home');
  }

  void _leaveHome() {
    _invalidateMasteryIfSaved();
    if (!mounted) return;
    popOrGo(context, '/home');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final quizAsync = ref.watch(quizControllerProvider(widget.mode));
    final state = quizAsync.value;

    Widget? trailing;
    if (state is QuizActive) {
      trailing = Text('${state.index + 1}/${state.total}');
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
                title: 'Trắc nghiệm',
                leading: IconButton(
                  icon: const Icon(Icons.close),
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

  Widget _buildBody(QuizState? state) {
    if (state == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return switch (state) {
      QuizLoading() => const Center(child: CircularProgressIndicator()),
      QuizError(:final error) => _ErrorView(
          message: error is OfflineDataUnavailableException
              ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
              : error is StateError
                  ? error.message
                  : 'Không thể khởi tạo bài kiểm tra.',
          onRetry: () =>
              ref.invalidate(quizControllerProvider(widget.mode)),
        ),
      QuizEmpty() => _EmptyView(
          onLearnNew: () => context.go('/topics'),
        ),
      QuizCompleted(:final summary) => SessionCompletedView(
          summary: summary,
          doneLabel: 'Về Trang chủ',
          onDone: _leaveHome,
        ),
      QuizActive() => _buildActive(state),
    };
  }

  Widget _buildActive(QuizActive active) {
    final question = active.current;
    final result = active.result;
    final correctId = question.vocab.id;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppProgressBar(
            value: active.total == 0
                ? 0
                : (active.index + 1) / active.total,
          ),
          const SizedBox(height: 12),
          _QuestionCard(
            vocab: question.vocab,
            isSpeaking: _playing,
            onSpeak: () => _toggleSpeak(question.vocab.word),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < question.options.length; i++)
            _OptionRow(
              letter: String.fromCharCode(65 + i),
              option: question.options[i],
              state: result == null
                  ? _OptionRowState.normal
                  : question.options[i].id == correctId
                      ? _OptionRowState.correct
                      : i == result.selectedOptionIndex
                          ? _OptionRowState.wrong
                          : _OptionRowState.normal,
              onTap: result == null
                  ? () => _controller.answer(i)
                  : null,
            ),
          if (result != null) ...[
            const SizedBox(height: 16),
            _FeedbackBar(result: result, meaning: question.vocab.meaning),
            const SizedBox(height: 12),
            AppButton(
              label: 'Tiếp tục',
              expanded: true,
              onPressed: () => _controller.continueNext(),
            ),
          ],
        ],
      ),
    );
  }
}

/// Thẻ câu hỏi (HTML L14: 328×176, padding 20, bo 12).
class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.vocab,
    required this.isSpeaking,
    required this.onSpeak,
  });

  final Vocabulary vocab;
  final bool isSpeaking;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 176,
      child: AppCard(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Chọn nghĩa đúng của từ',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                vocab.word,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                vocab.ipa,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onSpeak,
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(
                      Icons.volume_up_outlined,
                      size: 24,
                      color: isSpeaking ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _OptionRowState { normal, correct, wrong }

/// Một hàng đáp án (HTML L14: cao 56, bo 12, ô chữ cái tròn 28).
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.letter,
    required this.option,
    required this.state,
    this.onTap,
  });

  final String letter;
  final Vocabulary option;
  final _OptionRowState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final Color border;
    final Color background;
    final Color circleBg;
    final Color circleFg;
    switch (state) {
      case _OptionRowState.normal:
        border = scheme.outlineVariant;
        background = scheme.surfaceContainerLowest;
        circleBg = scheme.surfaceContainerHigh;
        circleFg = scheme.onSurfaceVariant;
      case _OptionRowState.correct:
        border = scheme.success;
        background = scheme.successContainer;
        circleBg = scheme.success;
        circleFg = Colors.white;
      case _OptionRowState.wrong:
        border = scheme.error;
        background = scheme.errorContainer;
        circleBg = scheme.error;
        circleFg = Colors.white;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: border,
                width: state == _OptionRowState.normal ? 1 : 2,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: circleBg,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    letter,
                    style: TextStyle(
                      color: circleFg,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    option.meaning,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                if (state == _OptionRowState.correct)
                  Icon(Icons.check, color: scheme.success)
                else if (state == _OptionRowState.wrong)
                  Icon(Icons.close, color: scheme.error),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Thanh phản hồi sau khi trả lời (HTML L14: min 56, padding 16).
class _FeedbackBar extends StatelessWidget {
  const _FeedbackBar({required this.result, required this.meaning});

  final AnswerFeedback result;
  final String meaning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final correct = result.isCorrect;
    final background = correct ? scheme.successContainer : scheme.errorContainer;
    final foreground = correct ? scheme.success : scheme.error;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            correct ? Icons.check : Icons.info_outline,
            color: foreground,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              correct
                  ? 'Chính xác!'
                  : 'Chưa đúng. Đáp án đúng: $meaning',
              style: theme.textTheme.titleMedium?.copyWith(color: foreground),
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
            Text(
              'Hãy học thêm từ',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Bạn cần học ít nhất 4 từ để bắt đầu bài kiểm tra.',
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
