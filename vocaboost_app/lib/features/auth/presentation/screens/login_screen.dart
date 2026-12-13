import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/placeholder_image.dart';
import '../../../../core/constants/ui_constants.dart';
import '../../domain/auth_validator.dart';
import '../providers/auth_providers.dart';

/// L01 Login — Email/Password + Google Sign-In.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _busy => ref.watch(authControllerProvider).isLoading;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final emailError = validateEmail(email);
    final passwordError = validatePassword(password);
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
    });
    if (emailError != null || passwordError != null) return;

    final info = await ref
        .read(authControllerProvider.notifier)
        .loginWithEmail(email: email, password: password);
    if (!mounted || info == null) return;
    setState(() {
      if (info.field == 'email') {
        _emailError = info.message;
      } else {
        _passwordError = info.message;
      }
    });
  }

  Future<void> _signInWithGoogle() async {
    final info =
        await ref.read(authControllerProvider.notifier).signInWithGoogle();
    if (!mounted || info == null || info.message.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(info.message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 96),
              const PlaceholderImage(
                size: 96,
                borderRadius: 24,
                icon: Icons.image_outlined,
                iconSize: 48,
              ),
              const SizedBox(height: 16),
              Text(
                'VocaBoost',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                UiConstants.appSlogan,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppTextField(
                  label: 'Email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  errorText: _emailError,
                  onChanged: (_) {
                    if (_emailError != null) setState(() => _emailError = null);
                  },
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppTextField(
                  label: 'Mật khẩu',
                  controller: _passwordController,
                  obscureText: true,
                  obscureToggleEnabled: true,
                  textInputAction: TextInputAction.done,
                  errorText: _passwordError,
                  onChanged: (_) {
                    if (_passwordError != null) {
                      setState(() => _passwordError = null);
                    }
                  },
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppButton(
                  label: 'Đăng nhập',
                  expanded: true,
                  onPressed: _busy ? null : _submit,
                ),
              ),
              const SizedBox(height: 16),
              const _OrDivider(),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppButton(
                  variant: AppButtonVariant.outlined,
                  label: 'Tiếp tục với Google',
                  expanded: true,
                  icon: const _GoogleIcon(),
                  onPressed: _busy ? null : _signInWithGoogle,
                ),
              ),
              const SizedBox(height: 16),
              AppButton(
                variant: AppButtonVariant.text,
                label: 'Chưa có tài khoản? Đăng ký',
                onPressed: _busy ? null : () => context.go('/register'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// Divider "hoặc" giữa nút đăng nhập và Google.
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(child: Container(height: 1, color: theme.colorScheme.outlineVariant)),
          const SizedBox(width: 12),
          Text(
            'hoặc',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(width: 12),
          Expanded(child: Container(height: 1, color: theme.colorScheme.outlineVariant)),
        ],
      ),
    );
  }
}

class _GoogleIcon extends StatelessWidget {
  const _GoogleIcon();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(Icons.image_outlined, size: 16, color: scheme.primary),
    );
  }
}
