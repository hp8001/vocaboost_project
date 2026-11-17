/// Model bản ghi bảng xếp hạng — collection Firestore `leaderboard/{uid}`.
///
/// Domain thuần Dart: không import Firebase/Flutter.
/// Đây là bản chiếu công khai tối thiểu (do script đồng bộ ghi)
/// để Leaderboard không cần đọc hồ sơ `users` của người khác.
class LeaderboardEntry {
  LeaderboardEntry({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    required this.weeklyXP,
    required DateTime weeklyXPResetAt,
  }) : weeklyXPResetAt = weeklyXPResetAt.toUtc();

  /// Trùng `users.uid`, đồng thời là id tài liệu.
  final String uid;

  final String displayName;
  final String? photoUrl;

  /// XP đã xác thực trong tuần hiện tại.
  final int weeklyXP;

  /// 00:00 thứ Hai kế tiếp theo UTC+7 = thời điểm tuần này hết hiệu lực.
  final DateTime weeklyXPResetAt;

  factory LeaderboardEntry.fromMap(Map<String, dynamic> map) {
    return LeaderboardEntry(
      uid: _require<String>(map, 'uid'),
      displayName: _require<String>(map, 'displayName'),
      photoUrl: map['photoUrl'] as String?,
      weeklyXP: _require<int>(map, 'weeklyXP'),
      weeklyXPResetAt: _require<DateTime>(map, 'weeklyXPResetAt').toUtc(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'weeklyXP': weeklyXP,
      'weeklyXPResetAt': weeklyXPResetAt,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LeaderboardEntry &&
            uid == other.uid &&
            displayName == other.displayName &&
            photoUrl == other.photoUrl &&
            weeklyXP == other.weeklyXP &&
            weeklyXPResetAt == other.weeklyXPResetAt;
  }

  @override
  int get hashCode => Object.hash(uid, displayName, photoUrl, weeklyXP, weeklyXPResetAt);

  @override
  String toString() =>
      'LeaderboardEntry(uid: $uid, displayName: $displayName, weeklyXP: $weeklyXP)';
}

T _require<T>(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    throw FormatException('Thiếu field bắt buộc "$key".');
  }
  return value as T;
}
