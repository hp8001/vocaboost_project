import 'package:vocaboost_app/features/gamification/data/firestore_badge_master_repository.dart';
import 'package:vocaboost_app/features/gamification/data/user_badge_shelf_repository.dart';
import 'package:vocaboost_app/features/gamification/domain/badge_definition.dart';
import 'package:vocaboost_app/features/gamification/domain/user_badge.dart';

/// Fake [BadgeMasterRepository] đếm số lần gọi, cho phép cấu hình lỗi/dữ liệu.
class FakeBadgeMasterRepository implements BadgeMasterRepository {
  FakeBadgeMasterRepository({this.badges = const [], this.errorToThrow});

  List<BadgeDefinition> badges;
  Object? errorToThrow;
  int fetchAllCalls = 0;

  @override
  Future<List<BadgeDefinition>> fetchAll() async {
    fetchAllCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    return badges;
  }
}

/// Fake [UserBadgeShelfRepository] đếm số lần gọi, ghi lại các lần markNotified.
class FakeUserBadgeShelfRepository implements UserBadgeShelfRepository {
  FakeUserBadgeShelfRepository({this.badges = const [], this.errorToThrow});

  List<UserBadge> badges;
  Object? errorToThrow;
  int fetchAllCalls = 0;
  final List<List<String>> markedNotifiedCalls = [];

  @override
  Future<List<UserBadge>> fetchAll(String uid) async {
    fetchAllCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    return badges;
  }

  @override
  Future<void> markNotified(String uid, List<String> badgeIds) async {
    final e = errorToThrow;
    if (e != null) throw e;
    markedNotifiedCalls.add(List.of(badgeIds));
  }
}

/// Mẫu [BadgeDefinition] cho test.
BadgeDefinition makeBadge({
  String id = 'first_word',
  String nameVi = 'Bước đầu tiên',
  String icon = '🌱',
  String description = 'Học từ vựng đầu tiên',
  String conditionType = 'words_learned',
  int conditionValue = 1,
}) =>
    BadgeDefinition(
      id: id,
      nameVi: nameVi,
      icon: icon,
      description: description,
      conditionType: conditionType,
      conditionValue: conditionValue,
    );

/// Mẫu [UserBadge] cho test.
UserBadge makeUserBadge({
  required String badgeId,
  required DateTime earnedAt,
  bool notified = false,
}) =>
    UserBadge(badgeId: badgeId, earnedAt: earnedAt, notified: notified);
