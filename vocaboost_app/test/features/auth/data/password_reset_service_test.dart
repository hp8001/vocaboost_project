import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/auth/data/password_reset_service.dart';

void main() {
  group('mapPasswordResetErrorCode', () {
    test('user-not-found được coi là đã gửi (không tiết lộ email)', () {
      expect(mapPasswordResetErrorCode('user-not-found'),
          PasswordResetOutcome.sent);
    });

    test('invalid-email', () {
      expect(mapPasswordResetErrorCode('invalid-email'),
          PasswordResetOutcome.invalidEmail);
    });

    test('too-many-requests', () {
      expect(mapPasswordResetErrorCode('too-many-requests'),
          PasswordResetOutcome.tooManyRequests);
    });

    test('network-request-failed', () {
      expect(mapPasswordResetErrorCode('network-request-failed'),
          PasswordResetOutcome.network);
    });

    test('mã lỗi khác → failed', () {
      expect(mapPasswordResetErrorCode('internal-error'),
          PasswordResetOutcome.failed);
      expect(mapPasswordResetErrorCode(''), PasswordResetOutcome.failed);
    });
  });
}
