import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/auth/domain/auth_destination.dart';

void main() {
  group('decideAuthRedirect', () {
    test('đang kiểm tra (auth loading) -> splash', () {
      final decision = decideAuthRedirect(
        isLoading: true,
        isSignedIn: false,
        onboardingSeen: false,
        profileStatus: ProfileStatus.missing,
      );
      expect(decision.destination, AuthDestination.splash);
    });

    test('chưa đăng nhập + chưa xem onboarding -> onboarding', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: false,
        onboardingSeen: false,
        profileStatus: ProfileStatus.missing,
      );
      expect(decision.destination, AuthDestination.onboarding);
    });

    test('chưa đăng nhập + đã xem onboarding -> login', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: false,
        onboardingSeen: true,
        profileStatus: ProfileStatus.missing,
      );
      expect(decision.destination, AuthDestination.login);
    });

    test('hồ sơ đang tải (profileStatus=loading) -> splash', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        profileStatus: ProfileStatus.loading,
      );
      expect(decision.destination, AuthDestination.splash);
    });

    test('lỗi đọc hồ sơ (profileStatus=error) -> splash', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        profileStatus: ProfileStatus.error,
      );
      expect(decision.destination, AuthDestination.splash);
    });

    test('hồ sơ chưa tồn tại (profileStatus=missing) -> splash', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        profileStatus: ProfileStatus.missing,
      );
      expect(decision.destination, AuthDestination.splash);
    });

    test('learner có hồ sơ hợp lệ -> home', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        profileStatus: ProfileStatus.ready,
        role: 'learner',
        isDisabled: false,
      );
      expect(decision.destination, AuthDestination.home);
    });

    test('admin có hồ sơ hợp lệ -> admin', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        profileStatus: ProfileStatus.ready,
        role: 'admin',
        isDisabled: false,
      );
      expect(decision.destination, AuthDestination.admin);
    });

    test('bị khóa (isDisabled=true) -> login', () {
      final decision = decideAuthRedirect(
        isLoading: false,
        isSignedIn: true,
        onboardingSeen: true,
        profileStatus: ProfileStatus.ready,
        role: 'learner',
        isDisabled: true,
      );
      expect(decision.destination, AuthDestination.login);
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
