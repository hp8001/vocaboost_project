/// Model huy hiệu người dùng — collection con `users/{uid}/badges/{badgeId}`.
///
/// Domain thuần Dart: không import Firebase/Flutter.
/// Lưu ý: `uid` không nằm trong document, suy ra từ đường dẫn
/// và do lớp data truyền khi đọc/ghi.
class UserBadge {
  UserBadge({
    required this.badgeId,
    required DateTime earnedAt,
    required this.notified,
  }) : earnedAt = earnedAt.toUtc();

  /// FK → `badges_master.id`; đồng thời là id tài liệu.
  final String badgeId;

  final DateTime earnedAt;
  final bool notified;

  factory UserBadge.fromMap(Map<String, dynamic> map) {
    return UserBadge(
      badgeId: _require<String>(map, 'badgeId'),
      earnedAt: _require<DateTime>(map, 'earnedAt').toUtc(),
      notified: _require<bool>(map, 'notified'),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'badgeId': badgeId,
      'earnedAt': earnedAt,
      'notified': notified,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is UserBadge &&
            badgeId == other.badgeId &&
            earnedAt == other.earnedAt &&
            notified == other.notified;
  }

  @override
  int get hashCode => Object.hash(badgeId, earnedAt, notified);

  @override
  String toString() => 'UserBadge(badgeId: $badgeId, notified: $notified)';
}

T _require<T>(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    throw FormatException('Thiếu field bắt buộc "$key".');
  }
  return value as T;
}
