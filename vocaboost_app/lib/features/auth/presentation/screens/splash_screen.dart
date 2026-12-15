import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/asset_paths.dart';
import '../../../../core/constants/auth_constants.dart';
import '../../../../core/constants/ui_constants.dart';
import '../../../../core/widgets/app_button.dart';
import '../providers/auth_providers.dart';
import '../splash_status_message.dart';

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
  Timer? _watchdogTimer;
  bool _timedOut = false;

  /// Bộ đếm chống nhấp nháy cho trạng thái "thiếu hồ sơ" (B1).
  Timer? _missingGraceTimer;
  bool _profileMissingConfirmed = false;
  bool _prevMissing = false;

  @override
  void initState() {
    super.initState();
    _watchdogTimer = Timer(SplashConstants.splashTimeout, () {
      if (mounted) setState(() => _timedOut = true);
    });
  }

  @override
  void dispose() {
    _watchdogTimer?.cancel();
    _missingGraceTimer?.cancel();
    super.dispose();
  }

  void _retry() {
    setState(() {
      _timedOut = false;
      _profileMissingConfirmed = false;
    });
    _watchdogTimer?.cancel();
    _watchdogTimer = Timer(SplashConstants.splashTimeout, () {
      if (mounted) setState(() => _timedOut = true);
    });
    // Đặt lại bộ đếm grace — sẽ tự khởi động lại ở build nếu trạng thái
    // "thiếu hồ sơ" vẫn còn sau khi provider reload.
    _missingGraceTimer?.cancel();
    _missingGraceTimer = null;
    _prevMissing = false;
    ref.invalidate(currentUserProfileProvider);
    ref.invalidate(authStateProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onv = scheme.onSurfaceVariant;

    final authAsync = ref.watch(authStateProvider);
    final profileAsync = ref.watch(currentUserProfileProvider);
    final signedIn = authAsync.value != null;

    // Lỗi đọc hồ sơ (khi đã đăng nhập).
    final Object? profileError =
        (signedIn && profileAsync.hasError) ? profileAsync.error : null;

    // Thiếu hồ sơ: đã đăng nhập + hồ sơ đã tải xong và null (server xác nhận
    // document users/{uid} chưa tồn tại — snapshot cache null đã bị lọc bởi provider).
    final profileMissing = signedIn &&
        profileAsync.hasValue &&
        profileAsync.value == null &&
        !profileAsync.isLoading &&
        !profileAsync.hasError;

    // Chống nhấp nháy (B1): chỉ "xác nhận" thiếu hồ sơ nếu trạng thái này kéo
    // dài liên tục ≥ profileMissingGrace. Hủy/đặt lại khi trạng thái đổi.
    if (profileMissing != _prevMissing) {
      _prevMissing = profileMissing;
      _missingGraceTimer?.cancel();
      _missingGraceTimer = null;
      _profileMissingConfirmed = false;
      if (profileMissing) {
        _missingGraceTimer = Timer(SplashConstants.profileMissingGrace, () {
          if (mounted) setState(() => _profileMissingConfirmed = true);
        });
      }
    }

    final showAlert = _timedOut || profileError != null || _profileMissingConfirmed;

    final info = splashStatusInfo(
      signedIn: signedIn,
      authLoading: authAsync.isLoading,
      profileLoading: profileAsync.isLoading,
      profileError: profileError,
      timedOut: _timedOut,
      profileMissing: _profileMissingConfirmed,
    );

    // Biểu tượng cảnh báo theo ngữ cảnh (B2): wifi_off chỉ cho lỗi mạng/quá
    // hạn; các trường hợp còn lại (thiếu hồ sơ, permission-denied, lỗi khác)
    // dùng error_outline.
    final alertIcon =
        (info.kind == SplashAlertKind.network || info.kind == SplashAlertKind.timeout)
            ? Icons.wifi_off_outlined
            : Icons.error_outline;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 96,
                height: 96,
                child: Image(
                  image: AssetImage(AssetPaths.logo),
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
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
                Icon(alertIcon, size: 32, color: scheme.error),
                const SizedBox(height: 12),
                Text(
                  info.message,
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