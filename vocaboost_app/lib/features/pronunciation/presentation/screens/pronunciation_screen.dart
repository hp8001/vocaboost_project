import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/navigation_utils.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/text_scale_clamp.dart';
import '../../../learning/presentation/widgets/quiz_state_views.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../domain/pronunciation_display.dart';
import '../../domain/pronunciation_score.dart';
import '../providers/pronunciation_providers.dart';

/// L06 — Màn Luyện phát âm (route /pronunciation).
///
/// Sử dụng [PronunciationController] có sẵn (P9-3a). CHƯA lưu dữ liệu
/// (không Firestore/XP/SessionType/huy hiệu — P9-4).
///
/// Pha listening: cả nút Dừng lẫn nút "Hủy" đều gọi
/// [PronunciationController.cancelListening] (hủy lượt, bỏ kết quả). Dịch vụ
/// chưa có "dừng và chấm" — người dùng ngừng nói khoảng hai giây thì app tự
/// chấm.
class PronunciationScreen extends ConsumerStatefulWidget {
  const PronunciationScreen({super.key});

  @override
  ConsumerState<PronunciationScreen> createState() => _PronunciationScreenState();
}

class _PronunciationScreenState extends ConsumerState<PronunciationScreen>
    with SingleTickerProviderStateMixin {
  /// Animation sóng nghe: chỉ repeat() khi phase == listening; dừng ngay khi
  /// rời pha đó (để các pha khác không có animation lặp làm hỏng pumpAndSettle);
  /// dispose khi tháo màn.
  late final AnimationController _waveController;
  bool _wasListening = false;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  void _syncWave(PronunciationState? state) {
    final isListening = state is PronunciationActive &&
        state.phase == PronunciationPhase.listening &&
        !MediaQuery.of(context).disableAnimations;
    if (isListening == _wasListening) return;
    _wasListening = isListening;
    if (isListening) {
      _waveController.repeat();
    } else {
      _waveController.stop();
    }
  }

  void _startListening() {
    ref.read(pronunciationControllerProvider.notifier).startListening();
  }

  void _cancelListening() {
    ref.read(pronunciationControllerProvider.notifier).cancelListening();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(pronunciationControllerProvider);
    final state = async.value;
    _syncWave(state);

    return TextScaleClamp(
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, Object? result) {
          if (!didPop) {
            ref.read(pronunciationControllerProvider.notifier).exitEarly();
            if (context.mounted) popOrGo(context, '/home');
          }
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                AppTopBar(
                  title: 'Luyện phát âm',
                  leading: IconButton(
                    key: const Key('pronunciationBack'),
                    icon: const Icon(Icons.arrow_back),
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    onPressed: () {
                      ref
                          .read(pronunciationControllerProvider.notifier)
                          .exitEarly();
                      if (context.mounted) popOrGo(context, '/home');
                    },
                  ),
                ),
                Expanded(child: _buildBody(state)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(PronunciationState? state) {
    if (state == null) {
      return const Center(
        key: Key('pronunciation-loading'),
        child: CircularProgressIndicator(),
      );
    }
    return switch (state) {
      PronunciationLoading() => const Center(
          key: Key('pronunciation-loading'),
          child: CircularProgressIndicator(),
        ),
      PronunciationError(:final error) => QuizErrorView(
          key: const Key('pronunciation-error'),
          message: error is StateError
              ? error.message
              : 'Không thể khởi tạo phiên luyện phát âm.',
          onRetry: () => ref.invalidate(pronunciationControllerProvider),
        ),
      PronunciationEmpty() => const _EmptyView(),
      PronunciationCompleted() => _CompletedView(
          onPracticeAgain: () => ref.invalidate(pronunciationControllerProvider),
          onHome: () => popOrGo(context, '/home'),
        ),
      PronunciationActive() => _buildActive(state),
    };
  }

  Widget _buildActive(PronunciationActive active) {
    return KeyedSubtree(
      key: const ValueKey('pronunciation-active'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _WordHeader(
              vocab: active.current,
              onPlaySample: () =>
                  ref.read(pronunciationControllerProvider.notifier).playSample(),
            ),
            const SizedBox(height: 24),
            switch (active.phase) {
              PronunciationPhase.ready => _ReadyView(
                  key: const Key('pronunciation-ready'),
                  onStart: _startListening,
                ),
              PronunciationPhase.listening => _ListeningView(
                  key: const Key('pronunciation-listening'),
                  animation: _waveController,
                  word: active.current.word,
                  onStop: _cancelListening,
                  onCancel: _cancelListening,
                ),
              PronunciationPhase.evaluating => const _EvaluatingView(
                  key: Key('pronunciation-evaluating'),
                ),
              PronunciationPhase.result => _ResultView(
                  key: const Key('pronunciation-result'),
                  active: active,
                  display: buildPronunciationDisplay(active.attempt!),
                  onRetry: () =>
                      ref.read(pronunciationControllerProvider.notifier).retry(),
                  onNext: () =>
                      ref.read(pronunciationControllerProvider.notifier).next(),
                ),
              PronunciationPhase.retry => _RetryProblemView(
                  key: const Key('pronunciation-retry'),
                  buttonKey: const Key('pronunciationMicRetry'),
                  message: _retryMessage(active.retryReason!),
                  onStart: _startListening,
                ),
              PronunciationPhase.speechProblem => _RetryProblemView(
                  key: const Key('pronunciation-speechproblem'),
                  buttonKey: const Key('pronunciationMicSpeechProblem'),
                  message: _speechProblemMessage(active.speechProblemType!),
                  detail: kDebugMode ? active.speechProblemMessage : null,
                  onStart: _startListening,
                ),
            },
          ],
        ),
      ),
    );
  }
}

class _WordHeader extends StatelessWidget {
  const _WordHeader({required this.vocab, required this.onPlaySample});

  final Vocabulary vocab;
  final VoidCallback onPlaySample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        Text(
          vocab.word,
          style: theme.textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          vocab.ipa,
          style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          vocab.meaning,
          style: theme.textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        Center(
          child: AppButton(
            key: const Key('pronunciationSample'),
            label: 'Nghe mẫu',
            variant: AppButtonVariant.outlined,
            icon: Icon(Icons.volume_up_outlined, size: 18, color: scheme.primary),
            onPressed: onPlaySample,
          ),
        ),
      ],
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Bắt đầu đọc',
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 4,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Icon(Icons.mic, size: 32, color: scheme.onPrimaryContainer),
          ),
        ),
      ),
    );
  }
}

class _ReadyView extends StatelessWidget {
  const _ReadyView({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const SizedBox(height: 8),
        Center(
          child: _MicButton(
            key: const Key('pronunciationMicReady'),
            onTap: onStart,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Chạm micro rồi đọc to từ trên',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ListeningView extends StatelessWidget {
  const _ListeningView({
    super.key,
    required this.animation,
    required this.word,
    required this.onStop,
    required this.onCancel,
  });

  final Animation<double> animation;
  final String word;
  final VoidCallback onStop;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const SizedBox(height: 24),
        _WaveBars(animation: animation),
        const SizedBox(height: 24),
        Center(
          child: _StopButton(
            key: const Key('pronunciationStop'),
            onTap: onStop,
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Đang nghe… hãy đọc rõ từ $word',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: TextButton(
            key: const Key('pronunciationCancel'),
            onPressed: onCancel,
            child: const Text('Hủy'),
          ),
        ),
      ],
    );
  }
}

class _StopButton extends StatelessWidget {
  const _StopButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Dừng nghe',
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.primary, width: 2),
                  ),
                ),
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 4,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WaveBars extends StatelessWidget {
  const _WaveBars({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < 12; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Container(
                width: 8,
                height: 6 +
                    14 *
                        (0.5 +
                            0.5 *
                                math.sin(
                                  (animation.value * math.pi * 2) + i * 0.9,
                                )),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _EvaluatingView extends StatelessWidget {
  const _EvaluatingView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const SizedBox(height: 32),
        const Center(
          child: SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Đang chấm điểm…',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({
    super.key,
    required this.active,
    required this.display,
    required this.onRetry,
    required this.onNext,
  });

  final PronunciationActive active;
  final PronunciationDisplay display;
  final VoidCallback onRetry;
  final VoidCallback onNext;

  static String _tierLabel(PronunciationTier tier) => switch (tier) {
        PronunciationTier.excellent => 'Phát âm xuất sắc',
        PronunciationTier.good => 'Phát âm tốt',
        PronunciationTier.fair => 'Phát âm khá',
        PronunciationTier.needsWork => 'Cần luyện thêm',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final attempt = active.attempt!;
    final isLast = active.index + 1 >= active.total;
    return Column(
      children: [
        AppCard(
          key: const Key('pronunciationScoreCard'),
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('${attempt.score}', style: theme.textTheme.headlineSmall),
              const SizedBox(width: 4),
              Text(
                '/100',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  _tierLabel(attempt.tier),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _CharRow(label: 'Từ chuẩn', chars: display.targetChars),
        const SizedBox(height: 8),
        _CharRow(
          label: 'Hệ thống nghe được',
          chars: display.recognizedChars,
          icon: display.hasDifference
              ? Icons.warning_amber_rounded
              : Icons.check_circle_outline,
          iconColor: display.hasDifference ? scheme.warning : scheme.success,
        ),
        if (attempt.ignoredWordCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Chỉ chấm phần đầu tương ứng với từ cần luyện; phần đọc thừa đã được bỏ qua.',
              key: const Key('pronunciation-extra-words-note'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: AppButton(
                key: const Key('pronunciationRetryBtn'),
                label: 'Thử lại',
                variant: AppButtonVariant.outlined,
                expanded: true,
                onPressed: onRetry,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppButton(
                key: const Key('pronunciationNext'),
                label: isLast ? 'Hoàn thành' : 'Từ tiếp theo',
                expanded: true,
                onPressed: onNext,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CharRow extends StatelessWidget {
  const _CharRow({
    required this.label,
    required this.chars,
    this.icon,
    this.iconColor,
  });

  final String label;
  final List<PronunciationCharDisplay> chars;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          SizedBox(
            width: 136,
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: iconColor ?? scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  for (final c in chars)
                    TextSpan(
                      text: c.char,
                      style: c.isWrong
                          ? TextStyle(
                              color: scheme.error,
                              decoration: TextDecoration.underline,
                            )
                          : null,
                    ),
                ],
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _RetryProblemView extends StatelessWidget {
  const _RetryProblemView({
    super.key,
    required this.message,
    required this.buttonKey,
    required this.onStart,
    this.detail,
  });

  final String message;
  final String? detail;
  final Key buttonKey;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.warningContainer,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.warning),
          ),
          child: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: scheme.warning),
              const SizedBox(width: 12),
              Expanded(
                child: Text(message, style: theme.textTheme.bodyLarge),
              ),
            ],
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 12),
          Text(
            'Chi tiết kỹ thuật: $detail',
            key: const Key('pronunciation-speechproblem-detail'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 32),
        Center(child: _MicButton(key: buttonKey, onTap: onStart)),
        const SizedBox(height: 12),
        Text(
          'Chạm micro để thử lại',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      key: const Key('pronunciation-empty'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Bạn chưa có từ đã học để luyện phát âm.\nHãy học vài từ trước.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              key: const Key('pronunciationLearnNew'),
              label: 'Học từ mới',
              onPressed: () => context.go('/topics'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompletedView extends StatelessWidget {
  const _CompletedView({required this.onPracticeAgain, required this.onHome});

  final VoidCallback onPracticeAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      key: const Key('pronunciation-completed'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Hoàn thành!', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Bạn đã luyện hết các từ trong phiên này.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            AppButton(
              key: const Key('pronunciationPracticeAgain'),
              label: 'Luyện lại',
              variant: AppButtonVariant.outlined,
              onPressed: onPracticeAgain,
            ),
            const SizedBox(height: 12),
            AppButton(
              key: const Key('pronunciationGoHome'),
              label: 'Về trang chủ',
              onPressed: onHome,
            ),
          ],
        ),
      ),
    );
  }
}

String _retryMessage(RetryReason reason) => switch (reason) {
      RetryReason.lowConfidence =>
        'Mình chưa nghe rõ. Hãy đọc lại, gần micro hơn.',
      RetryReason.noSpeech =>
        'Mình không nghe thấy giọng nói. Hãy đọc to hơn và thử lại.',
      RetryReason.notEnglish => 'Không nhận diện được tiếng Anh, hãy thử lại.',
    };

String _speechProblemMessage(SpeechProblemType type) => switch (type) {
      SpeechProblemType.permissionDenied =>
        'Cần quyền micro để chấm phát âm. Hãy bật quyền micro cho VocaBoost (và cho ứng dụng Google) trong Cài đặt, rồi thử lại.',
      SpeechProblemType.unavailable =>
        'Dịch vụ nhận dạng giọng nói của thiết bị không phản hồi hoặc chưa được chọn làm dịch vụ mặc định. Hãy kiểm tra dịch vụ giọng nói của Google (đã cài, đã bật, đã cấp quyền micro, được chọn làm dịch vụ nhận dạng giọng nói) rồi thử lại.',
      SpeechProblemType.localeUnavailable =>
        'Thiết bị chưa hỗ trợ nhận dạng tiếng Anh (en-US). Hãy cài gói ngôn ngữ tiếng Anh cho nhận dạng giọng nói rồi thử lại.',
      SpeechProblemType.failure =>
        'Không nhận dạng được giọng nói. Hãy thử lại.',
    };






