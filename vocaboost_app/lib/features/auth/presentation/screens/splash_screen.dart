import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/placeholder_image.dart';
import '../providers/auth_providers.dart';

/// L10 Splash — logo + thương hiệu + spinner + trạng thái kiểm tra.
///
/// Không treo vô hạn: nếu auth/profile chưa hoàn tất sau [timeout], hiển thị
/// thông báo + nút "Thử lại" (invalidate provider để đăng ký lại stream auth).
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  static const _timeout = Duration(seconds: 12);

  Timer? _timer;
  bool _timedOut = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_timeout, () {
      if (mounted) setState(() => _timedOut = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _retry() {
    setState(() => _timedOut = false);
    ref.invalidate(currentUserProfileProvider);
    ref.invalidate(authStateProvider);
    // Hủy timer cũ trước khi tạo timer mới để không có 2 timer chạy song song.
    _timer?.cancel();
    _timer = Timer(_timeout, () {
      if (mounted) setState(() => _timedOut = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onv = scheme.onSurfaceVariant;

    final authAsync = ref.watch(authStateProvider);
    final profileAsync = ref.watch(currentUserProfileProvider);
    final signedIn = authAsync.value != null;

    // Khi đã đăng nhập mà đọc hồ sơ lỗi → hiện lỗi cụ thể.
    final String? profileError =
        (signedIn && profileAsync.hasError) ? '${profileAsync.error}' : null;

    final showAlert = _timedOut || profileError != null;

    // Chẩn đoán cụ thể điểm đang treo để dễ xác định nguyên nhân.
    final alertMessage = profileError ??
        (authAsync.isLoading || authAsync.value == null
            ? 'Chưa nhận được trạng thái đăng nhập từ Firebase Authentication.\n'
                  '(stream auth chưa phát — kiểm tra Google Play services / thử lại).'
            : profileAsync.isLoading
                ? 'Đang chờ Firestore đọc hồ sơ người dùng (quá 12 giây).\n'
                      'Kiểm tra kết nối tới Cloud Firestore.'
                : 'Việc kiểm tra tài khoản chưa hoàn tất. Thử lại.');

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
                'Học từ vựng tiếng Anh thông minh',
                style: theme.textTheme.bodyMedium?.copyWith(color: onv),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 52),
              if (!showAlert) ...[
                SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    backgroundColor: scheme.secondaryContainer,
                    valueColor: AlwaysStoppedAnimation(scheme.primary),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Đang kiểm tra tài khoản…',
                  style: theme.textTheme.bodyMedium?.copyWith(color: onv),
                  textAlign: TextAlign.center,
                ),
              ] else ...[
                Icon(Icons.wifi_off_outlined, size: 32, color: scheme.error),
                const SizedBox(height: 12),
                Text(
                  alertMessage,
                  style: theme.textTheme.bodyMedium?.copyWith(color: onv),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: 'Thử lại',
                  variant: AppButtonVariant.outlined,
                  onPressed: _retry,
                ),
                const SizedBox(height: 8),
                // Khác biệt so với wireframe L10: nút "Đăng xuất" chỉ xuất hiện
                // ở trạng thái lỗi/quá hạn để thoát khỏi phiên có Auth nhưng
                // không có hồ sơ hợp lệ (tự chữa khi tạo hồ sơ thất bại).
                AppButton(
                  label: 'Đăng xuất',
                  variant: AppButtonVariant.outlined,
                  onPressed: () => ref.read(authRepositoryProvider).signOut(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}