import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/navigation_utils.dart';
import '../../../../core/services/tts_service.dart';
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
import '../widgets/quiz_pop_scope.dart';
import '../widgets/quiz_state_views.dart';
import '../widgets/quiz_text_answer_panel.dart';
import '../widgets/session_completed_view.dart';

/// L16 — Màn Nghe và gõ (route /quiz/listen). flutter_tts phát âm từ; người
/// dùng gõ từ vừa nghe.
///
/// Hành vi phát âm (đúng wireframe):
/// - KHÔNG tự phát khi vào câu — chỉ phát khi người dùng chạm.
/// - Nút loa lớn phát ở tốc độ thường; nút 'Nghe chậm' phát chậm.
/// - Một trạng thái phát duy nhất: chạm nút khác khi đang phát → dừng cái cũ
///   rồi phát cái mới; chạm lại đúng nút đang phát → dừng. Dừng phát khi sang
///   câu mới, khi thoát, khi dispose. Phát lại được nhiều lần kể cả sau khi đã
///   trả lời.
/// - Từ đích KHÔNG bị lộ trước khi trả lời (không hiện trong UI/Semantics/
///   tooltip/label; nhãn trung tính 'Nghe từ'). Sau khi chấm mới hiện từ, phiên
///   âm và nghĩa.
/// - Lỗi âm thanh (onError) → thông báo tiếng Việt, không crash, không tính lượt.
class QuizListeningScreen extends ConsumerStatefulWidget {
  const QuizListeningScreen({super.key});

  @override
  ConsumerState<QuizListeningScreen> createState() => _QuizListeningScreenState();
}

class _QuizListeningScreenState extends ConsumerState<QuizListeningScreen> {
  late final TtsService _tts;
  bool _playing = false;
  bool _playingSlow = false;
  int? _lastQuestionIndex;

  /// True ngay sau một lần stop() do chính màn này yêu cầu — bỏ qua onError
  /// (nếu có) sinh ra từ việc dừng; được xóa khi nhận onCompleted hoặc khi bắt
  /// đầu phát mới.
  bool _stopRequested = false;

  /// True sau khi rời màn (dispose) — chặn mọi handler (onCompleted/onError)
  /// gọi setState trên element đã bị tháo gỡ.
  bool _disposed = false;

  QuizController get _controller =>
      ref.read(quizControllerProvider(QuizMode.listening).notifier);

  @override
  void initState() {
    super.initState();
    _tts = ref.read(ttsServiceProvider);
    _tts.onCompleted(() {
      if (_disposed) return;
      _stopRequested = false;
      if (mounted) {
        setState(() {
          _playing = false;
          _playingSlow = false;
        });
      }
    });
    _tts.onError((_) {
      if (_disposed) return;
      if (_stopRequested) {
        _stopRequested = false;
        return;
      }
      if (!mounted) return;
      setState(() {
        _playing = false;
        _playingSlow = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không phát được âm thanh. Kiểm tra giọng đọc tiếng Anh của thiết bị.',
          ),
        ),
      );
    });
    unawaited(_tts.initialize());
  }

  @override
  void dispose() {
    _disposed = true;
    // Chặn mọi lỗi âm thanh phát sinh từ việc dừng khi rời màn.
    _stopRequested = true;
    unawaited(_tts.stop());
    super.dispose();
  }

  Future<void> _speak(String word, {required bool slow}) async {
    // Chạm nút khác khi đang phát → dừng cái cũ rồi phát cái mới.
    if (_playing) {
      _stopRequested = true;
      await _tts.stop();
    }
    _stopRequested = false;
    await _tts.speak(word, slow: slow);
    if (!mounted) return;
    setState(() {
      _playing = true;
      _playingSlow = slow;
    });
  }

  Future<void> _toggleSpeak(String word, {required bool slow}) async {
    // Chạm lại đúng nút đang phát → dừng.
    if (_playing && _playingSlow == slow) {
      _stopRequested = true;
      await _tts.stop();
      _stopRequested = false;
      if (mounted) {
        setState(() {
          _playing = false;
          _playingSlow = false;
        });
      }
      return;
    }
    await _speak(word, slow: slow);
  }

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
    final quizAsync = ref.watch(quizControllerProvider(QuizMode.listening));
    final state = quizAsync.value;

    Widget? trailing;
    if (state is QuizActive) {
      trailing = Text(
        '${state.index + 1}/${state.total}',
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      );
    }

    return QuizPopScope(
      onBack: _handleBack,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              AppTopBar(
                title: 'Nghe và gõ',
                leading: IconButton(
                  tooltip: 'Đóng',
                  icon: const Icon(Icons.close),
                  color: scheme.onSurfaceVariant,
                  onPressed: _handleBack,
                ),
                trailing: trailing,
              ),
              Expanded(child: _buildBody(state)),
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
      QuizError(:final error) => QuizErrorView(
          message: error is OfflineDataUnavailableException
              ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
              : error is StateError
                  ? error.message
                  : 'Không thể khởi tạo bài kiểm tra.',
          onRetry: () =>
              ref.invalidate(quizControllerProvider(QuizMode.listening)),
        ),
      QuizEmpty() => QuizEmptyView(onLearnNew: () => context.go('/topics')),
      QuizCompleted(:final summary) => SessionCompletedView(
          summary: summary,
          doneLabel: 'Về Trang chủ',
          onDone: _leaveHome,
        ),
      QuizActive() => _buildActive(state),
    };
  }

  Widget _buildActive(QuizActive active) {
    // Dừng phát khi sang câu mới.
    if (active.index != _lastQuestionIndex) {
      final wasPlaying = _playing;
      _lastQuestionIndex = active.index;
      if (wasPlaying) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(_tts.stop());
          setState(() {
            _playing = false;
            _playingSlow = false;
          });
        });
      }
    }

    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final vocab = active.current.vocab;
    final result = active.fillResult;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppProgressBar(
            value: active.total == 0 ? 0 : (active.index + 1) / active.total,
          ),
          const SizedBox(height: 16),
          Center(
            child: Semantics(
              label: 'Nghe từ',
              button: true,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const ValueKey('listen-speaker'),
                  customBorder: const CircleBorder(),
                  onTap: () => _toggleSpeak(vocab.word, slow: false),
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.primaryContainer,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 4,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.volume_up,
                      size: 48,
                      color: _playing && !_playingSlow
                          ? scheme.primary
                          : scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Chạm để nghe từ',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: AppButton(
              key: const ValueKey('listen-speak-slow'),
              label: 'Nghe chậm',
              variant: AppButtonVariant.outlined,
              icon: Icon(
                Icons.volume_up_outlined,
                size: 18,
                color: scheme.primary,
              ),
              onPressed: () => _toggleSpeak(vocab.word, slow: true),
            ),
          ),
          const SizedBox(height: 16),
          QuizTextAnswerPanel(
            label: 'Từ bạn nghe được',
            questionIndex: active.index,
            result: result,
            answerWord: vocab.word,
            onSubmit: _controller.submitText,
            onContinue: () => _controller.continueNext(),
            reveal: result == null ? null : _AnswerRevealCard(vocab: vocab),
          ),
        ],
      ),
    );
  }
}

/// Thẻ lộ đáp án sau khi chấm (HTML L16: card trắng, padding 16, gap 4).
/// Hiện từ (nhấn mạnh) + 'phiên âm · nghĩa'; nếu phiên âm rỗng chỉ hiện nghĩa.
class _AnswerRevealCard extends StatelessWidget {
  const _AnswerRevealCard({required this.vocab});

  final Vocabulary vocab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ipa = vocab.ipa.trim();
    final detail = ipa.isEmpty ? vocab.meaning : '$ipa · ${vocab.meaning}';
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(vocab.word, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            detail,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
