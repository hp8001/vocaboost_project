import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/auth_constants.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../data/password_reset_service.dart';
import '../../domain/auth_validator.dart';
import '../providers/password_reset_providers.dart';

/// Quên mật khẩu: nhập email → gửi email đặt lại mật khẩu mặc định của
/// Firebase. Không kiểm tra email đã đăng ký hay chưa. Sau khi gửi, nút mờ
/// và đếm ngược [PasswordResetConstants.resendCooldown] mới được gửi lại.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  /// Email điền sẵn (lấy từ ô email ở màn Đăng nhập).
  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final TextEditingController _emailController;
  Timer? _timer;
  String? _emailError;
  String? _failure;
  bool _sending = false;
  bool _sent = false;
  int _remaining = 0;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail ?? '');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _emailController.dispose();
    super.dispose();
  }

  bool get _locked => _sending || _remaining > 0;

  String get _buttonLabel {
    if (_sending) return 'Đang gửi...';
    if (_remaining > 0) return 'Gửi lại sau ${_remaining}s';
    if (_sent) return 'Gửi lại yêu cầu';
    return 'Gửi yêu cầu đổi mật khẩu';
  }

  Future<void> _send() async {
    if (_locked) return;
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    final emailError = validateEmail(email);
    setState(() {
      _emailError = emailError;
      _failure = null;
    });
    if (emailError != null) return;

    setState(() => _sending = true);
    final outcome =
        await ref.read(passwordResetServiceProvider).sendResetEmail(email);
    if (!mounted) return;
    setState(() {
      _sending = false;
      switch (outcome) {
        case PasswordResetOutcome.sent:
          _sent = true;
        case PasswordResetOutcome.invalidEmail:
          _emailError = 'Email không hợp lệ';
        case PasswordResetOutcome.tooManyRequests:
          _failure = 'Bạn thao tác quá nhiều lần. Vui lòng thử lại sau.';
        case PasswordResetOutcome.network:
          _failure = 'Không có kết nối mạng. Vui lòng thử lại.';
        case PasswordResetOutcome.failed:
          _failure = 'Không thể gửi email. Vui lòng thử lại.';
      }
    });
    if (outcome == PasswordResetOutcome.sent) _startCooldown();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _remaining = PasswordResetConstants.resendCooldown.inSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _remaining -= 1;
        if (_remaining <= 0) {
          _remaining = 0;
          timer.cancel();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Quên mật khẩu',
              leading: IconButton(
                tooltip: 'Quay lại',
                onPressed: () => context.go('/login'),
                icon: Icon(
                  Icons.chevron_left,
                  size: 24,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 20),
                      Text(
                        'Nhập email đã đăng ký tài khoản VocaBoost. '
                        'Chúng tôi sẽ gửi email hướng dẫn đặt lại mật khẩu.',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        label: 'Email',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        enabled: !_locked,
                        errorText: _emailError,
                        onChanged: (_) {
                          if (_emailError != null) {
                            setState(() => _emailError = null);
                          }
                        },
                        onSubmitted: (_) => _send(),
                      ),
                      const SizedBox(height: 24),
                      AppButton(
                        label: _buttonLabel,
                        expanded: true,
                        onPressed: _locked ? null : _send,
                      ),
                      if (_failure != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _failure!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: scheme.error),
                        ),
                      ],
                      if (_sent) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.mark_email_read_outlined,
                                color: scheme.onPrimaryContainer,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Đã gửi email. Vui lòng thực hiện theo '
                                  'hướng dẫn trong email (kiểm tra cả mục Spam).',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: AppButton(
                            variant: AppButtonVariant.text,
                            label: 'Quay về trang đăng nhập',
                            onPressed: () => context.go('/login'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
