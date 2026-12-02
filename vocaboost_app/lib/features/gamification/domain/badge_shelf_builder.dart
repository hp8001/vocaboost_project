import 'badge_definition.dart';
import 'user_badge.dart';

/// Một ô trong lưới huy hiệu (L09): định nghĩa + trạng thái đã đạt.
class BadgeShelfItem {
  const BadgeShelfItem({
    required this.definition,
    required this.earned,
    this.earnedAt,
  });

  final BadgeDefinition definition;
  final bool earned;

  /// Thời điểm đạt (UTC), chỉ có khi [earned] == true.
  final DateTime? earnedAt;
}

/// Builder thuần cho màn Huy hiệu: sắp xếp danh sách ô và tính các huy hiệu
/// chưa được thông báo. Không import Flutter/Firebase.
class BadgeShelfBuilder {
  const BadgeShelfBuilder();

  /// Thứ tự nhóm conditionType; các nhóm không quen biết xếp cuối.
  static const _groupOrder = [
    'words_learned',
    'streak',
    'topic_done',
    'pronunciation',
  ];

  static int _groupIndex(String conditionType) {
    final i = _groupOrder.indexOf(conditionType);
    return i == -1 ? _groupOrder.length : i;
  }

  /// Xây danh sách ô theo thứ tự xác định:
  /// nhóm words_learned → streak → topic_done → pronunciation → conditionType lạ;
  /// trong nhóm: conditionValue tăng dần, hòa theo id.
  List<BadgeShelfItem> build({
    required List<BadgeDefinition> master,
    required List<UserBadge> userBadges,
  }) {
    final ownedByBadgeId = <String, UserBadge>{};
    for (final ub in userBadges) {
      ownedByBadgeId[ub.badgeId] = ub;
    }
    final sortedMaster = [...master]..sort((a, b) {
        final byGroup =
            _groupIndex(a.conditionType).compareTo(_groupIndex(b.conditionType));
        if (byGroup != 0) return byGroup;
        final byValue = a.conditionValue.compareTo(b.conditionValue);
        if (byValue != 0) return byValue;
        return a.id.compareTo(b.id);
      });
    return [
      for (final def in sortedMaster)
        BadgeShelfItem(
          definition: def,
          earned: ownedByBadgeId.containsKey(def.id),
          earnedAt: ownedByBadgeId[def.id]?.earnedAt,
        ),
    ];
  }

  /// Các huy hiệu chưa được thông báo (notified == false) và còn trong master.
  /// Sắp theo earnedAt tăng dần rồi badgeId.
  List<BadgeDefinition> pendingNotifications({
    required List<BadgeDefinition> master,
    required List<UserBadge> userBadges,
  }) {
    final masterIds = {for (final def in master) def.id};
    final pending = <UserBadge>[
      for (final ub in userBadges)
        if (!ub.notified && masterIds.contains(ub.badgeId)) ub,
    ]..sort((a, b) {
        final byEarned = a.earnedAt.compareTo(b.earnedAt);
        if (byEarned != 0) return byEarned;
        return a.badgeId.compareTo(b.badgeId);
      });
    final byId = {for (final def in master) def.id: def};
    return [for (final ub in pending) byId[ub.badgeId]!];
  }
}
