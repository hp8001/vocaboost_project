import 'dart:async';

import 'package:vocaboost_app/features/profile/domain/profile_repository.dart';

/// Fake [ProfileRepository] cho test P11-1: ghi nhận lời gọi, có thể cấu hình
/// lỗi hoặc khóa lệnh ghi qua Completer (mô phỏng lệnh ghi treo qua timeout,
/// rồi completeError để test lỗi muộn không sập).
class FakeProfileRepository implements ProfileRepository {
  int displayNameCalls = 0;
  int dailyGoalCalls = 0;
  String? lastUid;
  String? lastDisplayName;
  int? lastDailyGoal;

  Object? displayNameErrorToThrow;
  Object? dailyGoalErrorToThrow;

  Completer<void>? displayNameGate;
  Completer<void>? dailyGoalGate;

  @override
  Future<void> updateDisplayName(String uid, String name) async {
    displayNameCalls++;
    lastUid = uid;
    lastDisplayName = name;
    final gate = displayNameGate;
    if (gate != null) await gate.future;
    final error = displayNameErrorToThrow;
    if (error != null) throw error;
  }

  @override
  Future<void> updateDailyGoal(String uid, int goal) async {
    dailyGoalCalls++;
    lastUid = uid;
    lastDailyGoal = goal;
    final gate = dailyGoalGate;
    if (gate != null) await gate.future;
    final error = dailyGoalErrorToThrow;
    if (error != null) throw error;
  }
}
