import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/navigation_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../vocabulary/domain/offline_data_policy.dart';
import '../../domain/fill_blank_helpers.dart';
import '../../domain/quiz_engine.dart';
import '../providers/learning_providers.dart';
import '../providers/quiz_providers.dart';
import '../widgets/feedback_bar.dart';
import '../widgets/quiz_pop_scope.dart';
import '../widgets/quiz_state_views.dart';
import '../widgets/session_completed_view.dart';

/// L15 — Màn Điền từ (route /quiz/fill). Người dùng nhập từ tiếng Anh, ngôn
/// ngữ được kiểm tra (heuristic tạm thời — P9 sẽ thay bằng ML Kit) trước khi
/// chấm.
class QuizFillScreen extends ConsumerStatefulWidget {
  const QuizFillScreen({super.key});

  @override
  ConsumerState<QuizFillScreen> createState() => _QuizFillScreenState();
}

class _QuizFillScreenState extends ConsumerState<QuizFillScreen> {
  final FocusNode _focusNode = FocusNode();

  /// Chữ hiện tại trong ô nhập (track qua onChanged vì AppTextField tự quản lý
  /// controller; reset khi chuyển câu qua key).
  String _text = '';
  int? _lastFilledIndex;

  /// Đang chờ [QuizController.submitText] trả về — vô hiệu nút Kiểm tra.
  bool _submitting = false;

  /// Lần gửi gần nhất trả về notEnglish — hiện lỗi ngôn ngữ.
  bool _wrongLanguage = false;

  QuizController get _controller =>
      ref.read(quizControllerProvider(QuizMode.fillBlank).notifier);

  /// Chỉ invalidate topicMastery khi có ≥ 1 tiến độ được lưu (giống L14).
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

  Future<void> _submit() async {
    if (_text.trim().isEmpty || _submitting) return;
    setState(() => _submitting = true);
    final result = await _controller.submitText(_text);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _wrongLanguage = result == SubmitTextResult.notEnglish;
    });
    // Ẩn bàn phím để không che nút "Tiếp tục" ở màn nhỏ (360×640).
    if (result == SubmitTextResult.accepted) {
      _focusNode.unfocus();
    }
  }

  void _onChanged(String value) {
    setState(() {
      _text = value;
      _wrongLanguage = false;
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final quizAsync = ref.watch(quizControllerProvider(QuizMode.fillBlank));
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
                title: 'Điền từ',
                leading: IconButton(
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
              ref.invalidate(quizControllerProvider(QuizMode.fillBlank)),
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
    // Mỗi câu mới: reset chữ track/state và tự focus ô nhập.
    if (active.index != _lastFilledIndex) {
      _lastFilledIndex = active.index;
      _text = '';
      _wrongLanguage = false;
      _submitting = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }

    final question = active.current;
    final vocab = question.vocab;
    final result = active.fillResult;
    final hint = buildFillBlankHint(vocab.word);
    final sentence = buildSentenceWithBlank(vocab.exampleEn, vocab.word);
    final canCheck = !_submitting && result == null && _text.trim().isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppProgressBar(
            value: active.total == 0 ? 0 : (active.index + 1) / active.total,
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 160),
            child: AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Nhập từ tiếng Anh có nghĩa',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    vocab.meaning,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gợi ý: ${hint.hint} (${hint.letterCount} chữ cái)',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ),
          // Câu ví dụ có chỗ trống; ẩn nếu exampleEn không chứa từ đích.
          if (sentence != null) ...[
            const SizedBox(height: 16),
            Text(
              sentence,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
          const SizedBox(height: 16),
          AppTextField(
            key: ValueKey('fill-field-${active.index}'),
            focusNode: _focusNode,
            label: 'Từ tiếng Anh',
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.none,
            textInputAction: TextInputAction.done,
            onChanged: result == null ? _onChanged : null,
            onSubmitted: (result == null && !_submitting)
                ? (_) => _submit()
                : null,
            errorText: _wrongLanguage && result == null
                ? 'Vui lòng nhập từ bằng tiếng Anh.'
                : null,
            showSuccess: result?.isCorrect ?? false,
            showErrorState: result != null && !result.isCorrect,
            readOnly: result != null,
          ),
          const SizedBox(height: 12),
          if (result == null)
            AppButton(
              label: 'Kiểm tra',
              expanded: true,
              onPressed: canCheck ? _submit : null,
            )
          else ...[
            AppFeedbackBar(
              isCorrect: result.isCorrect,
              message: result.isCorrect
                  ? 'Chính xác!'
                  : 'Chưa đúng. Đáp án đúng: ${vocab.word}',
            ),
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

