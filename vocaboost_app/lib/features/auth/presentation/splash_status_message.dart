import 'package:firebase_core/firebase_core.dart';

/// Các thông báo tiếng Việt thân thiện của màn Splash (P11-3).
///
/// Không chứa thuật ngữ kỹ thuật (Firebase, Firestore, stream, Google Play…).

/// Lỗi đọc hồ sơ do mạng / mất kết nối (FirebaseException code
/// unavailable / deadline-exceeded / network).
const splashMsgNetwork =
    'Không thể tải hồ sơ của bạn. Vui lòng kiểm tra kết nối mạng và thử lại.';

/// Lỗi permission-denied khi đọc hồ sơ.
const splashMsgPermission =
    'Tài khoản không có quyền truy cập hồ sơ. Vui lòng đăng xuất và đăng nhập lại.';

/// Lỗi đọc hồ sơ khác (kể cả không phải FirebaseException).
const splashMsgOtherError =
    'Đã xảy ra lỗi khi tải hồ sơ. Vui lòng thử lại.';

/// Quá hạn chờ trạng thái đăng nhập hoặc chờ hồ sơ.
const splashMsgTimeout =
    'Kết nối đang chậm hoặc bị gián đoạn. Vui lòng kiểm tra mạng và thử lại.';

/// Còn lại (mặc định).
const splashMsgFallback =
    'Chưa thể kiểm tra tài khoản. Vui lòng thử lại.';

/// Đã đăng nhập nhưng thiếu hồ sơ users/{uid} (B1).
const splashMsgMissingProfile =
    'Tài khoản chưa có hồ sơ. Vui lòng đăng xuất và đăng nhập lại để tạo hồ sơ.';

/// Phân loại ngữ cảnh cảnh báo — dùng để chọn icon (xem B2).
enum SplashAlertKind {
  /// Lỗi mạng khi đọc hồ sơ → icon wifi_off.
  network,

  /// Quá hạn → icon wifi_off.
  timeout,

  /// Thiếu hồ sơ users/{uid} → icon error_outline.
  missingProfile,

  /// Bị từ chối quyền → icon error_outline.
  permissionDenied,

  /// Lỗi khác → icon error_outline.
  otherError,

  /// Mặc định → icon error_outline.
  fallback,
}

/// Kết quả [splashStatusInfo]: thông báo + phân loại ngữ cảnh.
typedef SplashStatusInfo = ({String message, SplashAlertKind kind});

/// Hàm thuần quyết định thông báo Splash (P11-3).
///
/// Thứ tự ưu tiên:
/// 1. Đã đăng nhập và đọc hồ sơ lỗi → ánh xạ theo mã lỗi Firebase.
/// 2. Đã đăng nhập và thiếu hồ sơ (đã xác nhận grace) → thông báo thiếu.
/// 3. Quá hạn (timedOut) → thông báo kết nối chậm.
/// 4. Còn lại → thông báo mặc định.
SplashStatusInfo splashStatusInfo({
  required bool signedIn,
  required bool authLoading,
  required bool profileLoading,
  Object? profileError,
  required bool timedOut,
  bool profileMissing = false,
}) {
  if (signedIn && profileError != null) return _profileErrorInfo(profileError);
  if (signedIn && profileMissing) {
    return (message: splashMsgMissingProfile, kind: SplashAlertKind.missingProfile);
  }
  if (timedOut) {
    return (message: splashMsgTimeout, kind: SplashAlertKind.timeout);
  }
  return (message: splashMsgFallback, kind: SplashAlertKind.fallback);
}

SplashStatusInfo _profileErrorInfo(Object error) {
  const networkCodes = {'unavailable', 'deadline-exceeded', 'network'};
  final code = error is FirebaseException ? error.code : null;
  if (code != null && networkCodes.contains(code)) {
    return (message: splashMsgNetwork, kind: SplashAlertKind.network);
  }
  if (code == 'permission-denied') {
    return (message: splashMsgPermission, kind: SplashAlertKind.permissionDenied);
  }
  return (message: splashMsgOtherError, kind: SplashAlertKind.otherError);
}
