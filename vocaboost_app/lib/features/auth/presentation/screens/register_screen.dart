import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../domain/auth_validator.dart';
import '../providers/auth_providers.dart';

/// L12 Register — Tạo tài khoản (Email/Password + Google).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _busy => ref.watch(authControllerProvider).isLoading;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final name = _nameController.text;
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    setState(() {
      _nameError = validateDisplayName(name);
      _emailError = validateEmail(email);
      _passwordError = validatePassword(password);
      _confirmError = validateConfirmPassword(password, confirm);
    });
    if (_nameError != null ||
        _emailError != null ||
        _passwordError != null ||
        _confirmError != null) {
      return;
    }

    final info = await ref.read(authControllerProvider.notifier).register(
          displayName: name.trim(),
          email: email,
          password: password,
        );
    if (!mounted || info == null) return;
    switch (info.field) {
      case 'email':
        setState(() => _emailError = info.message);
      case 'password':
        setState(() => _passwordError = info.message);
      default:
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(info.message)));
    }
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
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Tạo tài khoản',
              leading: IconButton(
                onPressed: _busy ? null : () => context.go('/login'),
                icon: Icon(
                  Icons.chevron_left,
                  size: 24,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),
                      AppTextField(
                        label: 'Tên hiển thị',
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        errorText: _nameError,
                        onChanged: (_) {
                          if (_nameError != null) setState(() => _nameError = null);
                        },
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        label: 'Email',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        errorText: _emailError,
                        onChanged: (_) {
                          if (_emailError != null) setState(() => _emailError = null);
                        },
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        label: 'Mật khẩu',
                        controller: _passwordController,
                        obscureText: true,
                        obscureToggleEnabled: true,
                        helperText: 'Ít nhất 6 ký tự',
                        errorText: _passwordError,
                        onChanged: (_) {
                          if (_passwordError != null) {
                            setState(() => _passwordError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        label: 'Xác nhận mật khẩu',
                        controller: _confirmController,
                        obscureText: true,
                        obscureToggleEnabled: true,
                        textInputAction: TextInputAction.done,
                        errorText: _confirmError,
                        onChanged: (_) {
                          if (_confirmError != null) {
                            setState(() => _confirmError = null);
                          }
                        },
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 24),
                      AppButton(
                        label: 'Đăng ký',
                        expanded: true,
                        onPressed: _busy ? null : _submit,
                      ),
                      const SizedBox(height: 16),
                      const _OrDivider(),
                      const SizedBox(height: 8),
                      AppButton(
                        variant: AppButtonVariant.outlined,
                        label: 'Tiếp tục với Google',
                        expanded: true,
                        icon: const _GoogleIcon(),
                        onPressed: _busy ? null : _signInWithGoogle,
                      ),
                      const SizedBox(height: 16),
                      AppButton(
                        variant: AppButtonVariant.text,
                        label: 'Đã có tài khoản? Đăng nhập',
                        onPressed: _busy ? null : () => context.go('/login'),
                      ),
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

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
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
