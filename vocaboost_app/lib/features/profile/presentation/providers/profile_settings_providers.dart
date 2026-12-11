import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/profile_constants.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/firestore_profile_repository.dart';
import '../../domain/daily_goal_options.dart';
import '../../domain/profile_repository.dart';
import '../../domain/profile_validation.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => FirestoreProfileRepository(firestore: ref.watch(firestoreProvider)),
);

/// Kết quả lưu thay đổi hồ sơ.
sealed class ProfileSaveResult {
  const ProfileSaveResult();
}

/// Đã ghi thành công lên Firestore.
class ProfileSaveSuccess extends ProfileSaveResult {
  const ProfileSaveSuccess();
}

/// Hết profileSaveTimeout mà lệnh ghi chưa xong: lệnh vẫn nằm trong hàng đợi
/// Firestore, UI báo 'Đã lưu trên máy, sẽ đồng bộ khi có mạng'.
class ProfileSavePendingSync extends ProfileSaveResult {
  const ProfileSavePendingSync();
}

/// Giá trị không hợp lệ (kèm thông báo tiếng Việt) — không ghi.
class ProfileSaveInvalid extends ProfileSaveResult {
  const ProfileSaveInvalid(this.message);

  final String message;
}

/// Lỗi ghi (uid null hoặc repository ném lỗi trước timeout).
class ProfileSaveFailed extends ProfileSaveResult {
  const ProfileSaveFailed();
}

/// Ghi thay đổi hồ sơ (tên hiển thị, mục tiêu ngày).
///
/// Thứ tự: kiểm tra hợp lệ TRƯỚC khi ghi; uid null → failed; không nuốt lỗi
/// một cách im lặng (trả failed). Lỗi sau khi hết timeout (Future hoàn tất lỗi
/// muộn) được bắt, không ném — không làm sập app.
class ProfileSettingsController {
  ProfileSettingsController(
    this._ref, {
    this._saveTimeout = ProfileConstants.profileSaveTimeout,
  });

  final Ref _ref;
  final Duration _saveTimeout;

  ProfileRepository get _repository => _ref.read(profileRepositoryProvider);

  Future<ProfileSaveResult> saveDisplayName(String raw) async {
    final validation = ProfileValidation.displayName(raw);
    if (!validation.isValid) {
      return ProfileSaveInvalid(validation.errorMessage!);
    }
    return _write(
      (uid) => _repository.updateDisplayName(uid, validation.normalized),
    );
  }

  Future<ProfileSaveResult> saveDailyGoal(int goal) async {
    if (!DailyGoalOptions.isValid(goal)) {
      return ProfileSaveInvalid(
        'Mục tiêu ngày phải nằm trong khoảng ${ProfileConstants.dailyGoalMin}-'
        '${ProfileConstants.dailyGoalMax} và là bội của '
        '${ProfileConstants.dailyGoalStep}',
      );
    }
    return _write((uid) => _repository.updateDailyGoal(uid, goal));
  }

  /// Chạy [action] với timeout [profileSaveTimeout]. Trả savedPendingSync nếu
  /// hết timeout mà lệnh chưa xong; lỗi sớm → failed; lỗi muộn sau timeout được
  /// nuốt (không ném).
  Future<ProfileSaveResult> _write(Future<void> Function(String uid) action) async {
    final uid = _ref.read(authStateProvider).value;
    if (uid == null) return const ProfileSaveFailed();

    final completer = Completer<ProfileSaveResult>();
    final timer = Timer(_saveTimeout, () {
      if (!completer.isCompleted) {
        completer.complete(const ProfileSavePendingSync());
      }
    });

    // Không await trực tiếp trước khi trả completer.future: nếu lệnh ghi treo
    // qua timeout thì kết quả vẫn được trả về đúng hạn (savedPendingSync).
    unawaited(() async {
      try {
        await action(uid);
        if (!completer.isCompleted) {
          completer.complete(const ProfileSaveSuccess());
        }
      } catch (_) {
        if (!completer.isCompleted) {
          completer.complete(const ProfileSaveFailed());
        }
      } finally {
        timer.cancel();
      }
    }());

    return completer.future;
  }
}

/// Thời gian chờ ghi hồ sơ trước khi trả savedPendingSync (override trong test).
final profileSaveTimeoutProvider = Provider<Duration>(
  (_) => ProfileConstants.profileSaveTimeout,
);

final profileSettingsControllerProvider = Provider<ProfileSettingsController>(
  (ref) => ProfileSettingsController(
        ref,
        saveTimeout: ref.watch(profileSaveTimeoutProvider),
      ),
);
