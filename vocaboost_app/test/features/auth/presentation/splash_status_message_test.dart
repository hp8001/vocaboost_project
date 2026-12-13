import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/auth/presentation/splash_status_message.dart';

void main() {
  group('splashStatusInfo — ánh xạ lỗi đọc hồ sơ (profileError)', () {
    test('FirebaseException unavailable → thông báo mạng + kind network', () {
      final info = splashStatusInfo(
        signedIn: true,
        authLoading: false,
        profileLoading: false,
        profileError: FirebaseException(
            code: 'unavailable', message: 'x', plugin: 'firestore'),
        timedOut: false,
      );
      expect(info.message, splashMsgNetwork);
      expect(info.kind, SplashAlertKind.network);
    });

    test('FirebaseException deadline-exceeded → thông báo mạng', () {
      final info = splashStatusInfo(
        signedIn: true,
        authLoading: false,
        profileLoading: false,
        profileError: FirebaseException(
            code: 'deadline-exceeded', message: 'x', plugin: 'firestore'),
        timedOut: false,
      );
      expect(info.message, splashMsgNetwork);
      expect(info.kind, SplashAlertKind.network);
    });

    test('FirebaseException network → thông báo mạng', () {
      final info = splashStatusInfo(
        signedIn: true,
        authLoading: false,
        profileLoading: false,
        profileError: FirebaseException(
            code: 'network', message: 'x', plugin: 'firestore'),
        timedOut: false,
      );
      expect(info.message, splashMsgNetwork);
    });

    test('FirebaseException permission-denied → thông báo quyền + kind permissionDenied',
        () {
      final info = splashStatusInfo(
        signedIn: true,
        authLoading: false,
        profileLoading: false,
        profileError: FirebaseException(
            code: 'permission-denied', message: 'x', plugin: 'firestore'),
        timedOut: false,
      );
      expect(info.message, splashMsgPermission);
      expect(info.kind, SplashAlertKind.permissionDenied);
    });

    test('lỗi khác (không phải FirebaseException) → thông báo chung + kind otherError',
        () {
      final info = splashStatusInfo(
        signedIn: true,
        authLoading: false,
        profileLoading: false,
        profileError: Exception('Lỗi đọc hồ sơ test'),
        timedOut: false,
      );
      expect(info.message, splashMsgOtherError);
      expect(info.kind, SplashAlertKind.otherError);
    });

    test('FirebaseException mã không biết → thông báo chung', () {
      final info = splashStatusInfo(
        signedIn: true,
        authLoading: false,
        profileLoading: false,
        profileError: FirebaseException(
            code: 'unknown-code', message: 'x', plugin: 'firestore'),
        timedOut: false,
      );
      expect(info.message, splashMsgOtherError);
    });

    test('profileError được ưu tiên hơn timedOut', () {
      final info = splashStatusInfo(
        signedIn: true,
        authLoading: false,
        profileLoading: false,
        profileError: FirebaseException(
            code: 'unavailable', message: 'x', plugin: 'firestore'),
        timedOut: true,
      );
      expect(info.message, splashMsgNetwork);
    });
  });

  group('splashStatusInfo — quá hạn / thiếu hồ sơ / còn lại', () {
    test('timedOut (chưa đăng nhập) → thông báo timeout + kind timeout', () {
      final info = splashStatusInfo(
        signedIn: false,
        authLoading: true,
        profileLoading: false,
        profileError: null,
        timedOut: true,
      );
      expect(info.message, splashMsgTimeout);
      expect(info.kind, SplashAlertKind.timeout);
    });

    test('timedOut (đang chờ hồ sơ) → thông báo timeout', () {
      final info = splashStatusInfo(
        signedIn: true,
        authLoading: false,
        profileLoading: true,
        profileError: null,
        timedOut: true,
      );
      expect(info.message, splashMsgTimeout);
    });

    test('thiếu hồ sơ (profileMissing) → thông báo thiếu + kind missingProfile', () {
      final info = splashStatusInfo(
        signedIn: true,
        authLoading: false,
        profileLoading: false,
        profileError: null,
        timedOut: false,
        profileMissing: true,
      );
      expect(info.message, splashMsgMissingProfile);
      expect(info.kind, SplashAlertKind.missingProfile);
    });

    test('còn lại → thông báo fallback + kind fallback', () {
      final info = splashStatusInfo(
        signedIn: false,
        authLoading: false,
        profileLoading: false,
        profileError: null,
        timedOut: false,
      );
      expect(info.message, splashMsgFallback);
      expect(info.kind, SplashAlertKind.fallback);
    });
  });
}
