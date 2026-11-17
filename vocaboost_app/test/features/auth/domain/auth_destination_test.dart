import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/auth/domain/auth_destination.dart';

void main() {
  group('decideAuthRedirect', () {
    test('đang kiểm tra (loading) -> splash', () {
      final decision = decideAuthRedirect(
        isLoading: true,
        isSignedIn: false,
        onboardingSeen: false,
      );
      expect(decision.destination, AuthDestination.splash);
      expect(decision.forceSignOut, isFalse);
    });

    test('chưa đăng nhập + chưa xem onboarding -> onboarding', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: false,
        onboardingSeen: false,
      );
      expect(decision.destination, AuthDestination.onboarding);
      expect(decision.forceSignOut, isFalse);
    });

    test('chưa đăng nhập + đã xem onboarding -> login', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: false,
        onboardingSeen: true,
      );
      expect(decision.destination, AuthDestination.login);
    });

    test('learner đã đăng nhập -> home', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        role: 'learner',
        isDisabled: false,
      );
      expect(decision.destination, AuthDestination.home);
      expect(decision.forceSignOut, isFalse);
    });

    test('admin đã đăng nhập -> admin', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        role: 'admin',
        isDisabled: false,
      );
      expect(decision.destination, AuthDestination.admin);
    });

    test('bị khóa (isDisabled == true) -> login + cờ signOut', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        role: 'learner',
        isDisabled: true,
      );
      expect(decision.destination, AuthDestination.login);
      expect(decision.forceSignOut, isTrue);
    });

    test('role không xác định (null) mặc định learner -> home', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        role: null,
        isDisabled: false,
      );
      expect(decision.destination, AuthDestination.home);
    });
  });

  group('canAccessAdmin', () {
    test('chỉ admin được truy cập', () {
      expect(canAccessAdmin('admin'), isTrue);
      expect(canAccessAdmin('learner'), isFalse);
      expect(canAccessAdmin(null), isFalse);
    });
  });
}
