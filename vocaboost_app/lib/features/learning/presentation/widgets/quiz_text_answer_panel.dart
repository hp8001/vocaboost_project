import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../providers/quiz_providers.dart';
import 'feedback_bar.dart';

/// Khối ô nhập + nút 'Kiểm tra' + thanh phản hồi + nút 'Tiếp tục' dùng chung
/// cho các màn kiểm tra nhập chữ: Điền từ (L15) và Nghe và gõ (L16, P7b-3).
///
/// - Tách từ `QuizFillScreen._buildActive` — KHÔNG đổi giao diện/hành vi của
///   L15 (test L15 cũ vẫn xanh).
/// - [onSubmit] nhận chuỗi người dùng nhập và trả kết quả gửi của controller
///   ([SubmitTextResult]); [answerWord] dùng để dựng câu phản hồi sai.
/// - [reveal] là slot chèn GIỮA thanh phản hồi và nút 'Tiếp tục' (chỉ render
///   sau khi đã trả lời); L15 không truyền → không render gì. L16 truyền thẻ
///   lộ đáp án (từ + phiên âm · nghĩa).
class QuizTextAnswerPanel extends StatefulWidget {
  const QuizTextAnswerPanel({
    super.key,
    required this.label,
    required this.questionIndex,
    required this.result,
    required this.answerWord,
    required this.onSubmit,
    required this.onContinue,
    this.reveal,
  });

  /// Nhãn ô nhập (L15: 'Từ tiếng Anh'; L16: 'Từ bạn nghe được').
  final String label;

  /// Chỉ số câu hiện tại — khi đổi câu: reset chữ, bỏ lỗi ngôn ngữ và tự focus.
  final int questionIndex;

  /// Kết quả trả lời câu hiện tại (null = chưa trả lời).
  final FillFeedback? result;

  /// Từ đích để dựng câu 'Đáp án đúng: …'.
  final String answerWord;

  final Future<SubmitTextResult> Function(String text) onSubmit;
  final VoidCallback onContinue;

  /// Slot chèn giữa thanh phản hồi và nút 'Tiếp tục' (chỉ hiện sau khi chấm).
  final Widget? reveal;

  @override
  State<QuizTextAnswerPanel> createState() => _QuizTextAnswerPanelState();
}

class _QuizTextAnswerPanelState extends State<QuizTextAnswerPanel> {
  final FocusNode _focusNode = FocusNode();

  String _text = '';
  bool _submitting = false;
  bool _wrongLanguage = false;
  int? _lastIndex;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_text.trim().isEmpty || _submitting) return;
    setState(() => _submitting = true);
    final result = await widget.onSubmit(_text);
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
  Widget build(BuildContext context) {
    // Mỗi câu mới: reset chữ track/state và tự focus ô nhập.
    if (widget.questionIndex != _lastIndex) {
      _lastIndex = widget.questionIndex;
      _text = '';
      _wrongLanguage = false;
      _submitting = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }

    final result = widget.result;
    final canCheck = !_submitting && result == null && _text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          key: ValueKey('quiz-text-field-${widget.questionIndex}'),
          focusNode: _focusNode,
          label: widget.label,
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
                : 'Chưa đúng. Đáp án đúng: ${widget.answerWord}',
          ),
          if (widget.reveal != null) ...[
            const SizedBox(height: 12),
            widget.reveal!,
          ],
          const SizedBox(height: 12),
          AppButton(
            label: 'Tiếp tục',
            expanded: true,
            onPressed: widget.onContinue,
          ),
        ],
      ],
    );
  }
}
