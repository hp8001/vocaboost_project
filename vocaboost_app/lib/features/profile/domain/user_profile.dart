/// Model người dùng — collection Firestore `users/{uid}`.
///
/// Domain thuần Dart: không import Firebase/Flutter.
/// Mọi [DateTime] được chuẩn hóa và giữ ở chuẩn UTC —
/// việc chuyển đổi Timestamp ↔ DateTime thuộc về lớp data.
class UserProfile {
  UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.role = 'learner',
    required this.level,
    required this.totalXP,
    required this.currentStreak,
    required this.longestStreak,
    DateTime? lastStudyDate,
    required this.weeklyXP,
    required DateTime weeklyXPResetAt,
    required this.totalWordsLearned,
    this.dailyGoal = 10,
    this.isDisabled = false,
    required DateTime createdAt,
  })  : lastStudyDate = lastStudyDate?.toUtc(),
        weeklyXPResetAt = weeklyXPResetAt.toUtc(),
        createdAt = createdAt.toUtc();

  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;

  /// `learner` (mặc định) hoặc `admin`.
  final String role;

  final int level;
  final int totalXP;
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastStudyDate;
  final int weeklyXP;
  final DateTime weeklyXPResetAt;
  final int totalWordsLearned;

  /// Mục tiêu từ mới mỗi ngày (mặc định 10).
  final int dailyGoal;

  /// Admin đặt `true` để vô hiệu hóa account (mặc định false).
  final bool isDisabled;

  final DateTime createdAt;

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      uid: _require<String>(map, 'uid'),
      displayName: _require<String>(map, 'displayName'),
      email: _require<String>(map, 'email'),
      photoUrl: map['photoUrl'] as String?,
      role: map['role'] as String? ?? 'learner',
      level: _require<int>(map, 'level'),
      totalXP: _require<int>(map, 'totalXP'),
      currentStreak: _require<int>(map, 'currentStreak'),
      longestStreak: _require<int>(map, 'longestStreak'),
      lastStudyDate: (map['lastStudyDate'] as DateTime?)?.toUtc(),
      weeklyXP: _require<int>(map, 'weeklyXP'),
      weeklyXPResetAt: _require<DateTime>(map, 'weeklyXPResetAt').toUtc(),
      totalWordsLearned: _require<int>(map, 'totalWordsLearned'),
      dailyGoal: map['dailyGoal'] as int? ?? 10,
      isDisabled: map['isDisabled'] as bool? ?? false,
      createdAt: _require<DateTime>(map, 'createdAt').toUtc(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'photoUrl': photoUrl,
      'role': role,
      'level': level,
      'totalXP': totalXP,
      'currentStreak': currentStreak,
      'longestStreak': longestStreak,
      'lastStudyDate': lastStudyDate,
      'weeklyXP': weeklyXP,
      'weeklyXPResetAt': weeklyXPResetAt,
      'totalWordsLearned': totalWordsLearned,
      'dailyGoal': dailyGoal,
      'isDisabled': isDisabled,
      'createdAt': createdAt,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is UserProfile &&
            uid == other.uid &&
            displayName == other.displayName &&
            email == other.email &&
            photoUrl == other.photoUrl &&
            role == other.role &&
            level == other.level &&
            totalXP == other.totalXP &&
            currentStreak == other.currentStreak &&
            longestStreak == other.longestStreak &&
            lastStudyDate == other.lastStudyDate &&
            weeklyXP == other.weeklyXP &&
            weeklyXPResetAt == other.weeklyXPResetAt &&
            totalWordsLearned == other.totalWordsLearned &&
            dailyGoal == other.dailyGoal &&
            isDisabled == other.isDisabled &&
            createdAt == other.createdAt;
  }

  @override
  int get hashCode => Object.hash(
        uid,
        displayName,
        email,
        photoUrl,
        role,
        level,
        totalXP,
        currentStreak,
        longestStreak,
        lastStudyDate,
        weeklyXP,
        weeklyXPResetAt,
        totalWordsLearned,
        dailyGoal,
        isDisabled,
        createdAt,
      );

  @override
  String toString() => 'UserProfile(uid: $uid, displayName: $displayName, role: $role)';
}

T _require<T>(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    throw FormatException('Thiếu field bắt buộc "$key".');
  }
  return value as T;
}
