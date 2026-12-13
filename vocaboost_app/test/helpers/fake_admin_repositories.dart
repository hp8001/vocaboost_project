import 'dart:async';

import 'package:vocaboost_app/features/admin/domain/admin_stats_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_user_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_user_summary.dart';

/// Mốc thời gian cố định cho test admin: 2026-11-28 02:00Z (= 09:00 VN).
final defaultAdminNow = DateTime.utc(2026, 11, 28, 2, 0, 0);

class FakeAdminUserRepository implements AdminUserRepository {
  FakeAdminUserRepository({List<AdminUserSummary>? users})
      : users = users ?? [];

  List<AdminUserSummary> users;

  int fetchCalls = 0;
  Object? errorToThrow;
  Completer<void>? fetchGate;

  int setDisabledCalls = 0;
  final List<(String, bool)> setDisabledLog = [];
  Object? setDisabledErrorToThrow;
  Completer<void>? setDisabledGate;

  @override
  Future<List<AdminUserSummary>> fetchUsers() async {
    fetchCalls++;
    if (fetchGate != null) await fetchGate!.future;
    if (errorToThrow != null) throw errorToThrow!;
    return List.of(users);
  }

  @override
  Future<void> setDisabled({required String uid, required bool disabled}) async {
    setDisabledCalls++;
    setDisabledLog.add((uid, disabled));
    if (setDisabledGate != null) await setDisabledGate!.future;
    if (setDisabledErrorToThrow != null) throw setDisabledErrorToThrow!;
    final i = users.indexWhere((u) => u.uid == uid);
    if (i >= 0) users[i] = users[i].copyWith(isDisabled: disabled);
  }
}

class FakeAdminStatsRepository implements AdminStatsRepository {
  FakeAdminStatsRepository({
    this.overview = const AdminOverview(totalUsers: 0, totalVocabularies: 0, activeToday: 0),
  });

  AdminOverview overview;
  int fetchCalls = 0;
  Object? errorToThrow;
  Completer<void>? overviewGate;
  DateTime? lastNow;

  @override
  Future<AdminOverview> fetchOverview({required DateTime now}) async {
    fetchCalls++;
    lastNow = now;
    if (overviewGate != null) await overviewGate!.future;
    if (errorToThrow != null) throw errorToThrow!;
    return overview;
  }
}
