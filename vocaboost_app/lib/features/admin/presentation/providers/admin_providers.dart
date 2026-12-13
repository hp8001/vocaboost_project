import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/admin_constants.dart';
import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/firestore_admin_stats_repository.dart';
import '../../data/firestore_admin_user_repository.dart';
import '../../domain/admin_stats_repository.dart';
import '../../domain/admin_user_repository.dart';
import '../../domain/admin_user_summary.dart';

final adminUserRepositoryProvider = Provider<AdminUserRepository>(
  (ref) => FirestoreAdminUserRepository(ref.watch(firestoreProvider)),
);

final adminStatsRepositoryProvider = Provider<AdminStatsRepository>(
  (ref) => FirestoreAdminStatsRepository(ref.watch(firestoreProvider)),
);

/// Kết quả thao tác khóa/mở khóa từ [AdminUsersNotifier.setDisabled].
enum AdminToggleResult { success, error, timeout }

final adminOverviewProvider = AsyncNotifierProvider.autoDispose<
    AdminOverviewNotifier, AdminOverview>(AdminOverviewNotifier.new);

class AdminOverviewNotifier extends AsyncNotifier<AdminOverview> {
  @override
  Future<AdminOverview> build() {
    final now = ref.read(nowProvider)();
    return ref.read(adminStatsRepositoryProvider).fetchOverview(now: now);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(build);
  }
}

final adminUsersProvider = AsyncNotifierProvider.autoDispose<
    AdminUsersNotifier, List<AdminUserSummary>>(AdminUsersNotifier.new);

class AdminUsersNotifier extends AsyncNotifier<List<AdminUserSummary>> {
  @override
  Future<List<AdminUserSummary>> build() =>
      ref.read(adminUserRepositoryProvider).fetchUsers();

  /// Khóa/mở khóa với cập nhật lạc quan (optimistic) đúng phần tử `uid`.
  ///
  /// Thành công → giữ giá trị mới trong bộ nhớ (không đọc lại 200 doc).
  /// Lỗi / hết giờ → chỉ hoàn lại ĐÚNG phần tử uid đó về giá trị cũ
  /// (không khôi phục cả danh sách).
  Future<AdminToggleResult> setDisabled({
    required String uid,
    required bool disabled,
  }) async {
    final current = state.value;
    if (current == null) return AdminToggleResult.error;
    final index = current.indexWhere((u) => u.uid == uid);
    if (index < 0) return AdminToggleResult.error;

    state = AsyncData(
      [...current]..[index] = current[index].copyWith(isDisabled: disabled),
    );

    try {
      await ref
          .read(adminUserRepositoryProvider)
          .setDisabled(uid: uid, disabled: disabled)
          .timeout(AdminConstants.writeTimeout);
      return AdminToggleResult.success;
    } on TimeoutException {
      _revertElement(uid, disabled);
      return AdminToggleResult.timeout;
    } catch (_) {
      _revertElement(uid, disabled);
      return AdminToggleResult.error;
    }
  }

  void _revertElement(String uid, bool attemptedDisabled) {
    final latest = state.value;
    if (latest == null) return;
    final i = latest.indexWhere((u) => u.uid == uid);
    if (i < 0) return;
    state = AsyncData(
      [...latest]..[i] = latest[i].copyWith(isDisabled: !attemptedDisabled),
    );
  }
}
