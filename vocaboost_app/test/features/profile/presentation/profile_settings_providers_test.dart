import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/profile/presentation/providers/profile_settings_providers.dart';

import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_profile_repository.dart';

void main() {
  late SharedPreferences prefs;
  late FakeAuthRepository authRepo;
  late FakeProfileRepository profileRepo;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    authRepo = FakeAuthRepository();
    profileRepo = FakeProfileRepository();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(authRepo),
        profileRepositoryProvider.overrideWithValue(profileRepo),
        // Timeout ngắn để test savedPendingSync / lỗi muộn không chờ 5 giây.
        profileSaveTimeoutProvider.overrideWithValue(const Duration(milliseconds: 50)),
      ],
    );
    addTearDown(container.dispose);
  });

  /// Bật auth state với uid [uid] (cần listen trước khi emit — broadcast stream).
  void signIn(String uid) {
    container.listen(authStateProvider, (_, _) {});
    authRepo.emitUid(uid);
  }

  ProfileSettingsController ctrl() =>
      container.read(profileSettingsControllerProvider);

  group('ProfileSettingsController.saveDisplayName', () {
    test('tên không hợp lệ → invalid, không ghi', () async {
      signIn('u1');

      final result = await ctrl().saveDisplayName('A');

      expect(result, isA<ProfileSaveInvalid>());
      expect((result as ProfileSaveInvalid).message, contains('ít nhất'));
      expect(profileRepo.displayNameCalls, 0);
    });

    test('tên hợp lệ → ghi giá trị đã chuẩn hóa', () async {
      signIn('u1');

      final result = await ctrl().saveDisplayName('  Minh   Nguyen ');

      expect(result, isA<ProfileSaveSuccess>());
      expect(profileRepo.displayNameCalls, 1);
      expect(profileRepo.lastUid, 'u1');
      expect(profileRepo.lastDisplayName, 'Minh Nguyen');
    });

    test('uid null → failed, không ghi', () async {
      final result = await ctrl().saveDisplayName('Minh');

      expect(result, isA<ProfileSaveFailed>());
      expect(profileRepo.displayNameCalls, 0);
    });

    test('lỗi repo → failed', () async {
      signIn('u1');
      profileRepo.displayNameErrorToThrow = Exception('fail');

      final result = await ctrl().saveDisplayName('Minh');

      expect(result, isA<ProfileSaveFailed>());
    });

    test('hết timeout mà lệnh chưa xong → savedPendingSync', () async {
      signIn('u1');
      profileRepo.displayNameGate = Completer<void>();

      final result = await ctrl().saveDisplayName('Minh');

      expect(result, isA<ProfileSavePendingSync>());
      expect(profileRepo.displayNameCalls, 1);
      // Dọn: cho lệnh ghi hoàn tất (thành công) để không treo.
      profileRepo.displayNameGate!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });

    test('lỗi đến muộn sau khi đã trả savedPendingSync → không sập, không ném', () async {
      signIn('u1');
      profileRepo.displayNameGate = Completer<void>();

      final result = await ctrl().saveDisplayName('Minh');

      expect(result, isA<ProfileSavePendingSync>());

      // Lệnh ghi hoàn tất LỖI sau timeout — phải bị nuốt, không ném.
      profileRepo.displayNameGate!.completeError(Exception('late failure'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
  });

  group('ProfileSettingsController.saveDailyGoal', () {
    test('mục tiêu không hợp lệ → invalid, không ghi', () async {
      signIn('u1');

      final result = await ctrl().saveDailyGoal(7);

      expect(result, isA<ProfileSaveInvalid>());
      expect(profileRepo.dailyGoalCalls, 0);
    });

    test('mục tiêu hợp lệ → ghi', () async {
      signIn('u1');

      final result = await ctrl().saveDailyGoal(15);

      expect(result, isA<ProfileSaveSuccess>());
      expect(profileRepo.dailyGoalCalls, 1);
      expect(profileRepo.lastUid, 'u1');
      expect(profileRepo.lastDailyGoal, 15);
    });

    test('uid null → failed, không ghi', () async {
      final result = await ctrl().saveDailyGoal(15);

      expect(result, isA<ProfileSaveFailed>());
      expect(profileRepo.dailyGoalCalls, 0);
    });
  });
}
