/// Bản tóm tắt một người dùng cho phân hệ quản trị (collection `users/{uid}`).
///
/// Domain thuần Dart — không import Firebase/Flutter. Khác [UserProfile]:
/// - `uid` luôn lấy từ doc.id (không tin field 'uid' trong dữ liệu);
/// - parse KHOAN DUNG: thiếu / sai kiểu → giá trị mặc định, không bao giờ ném.
class AdminUserSummary {
  const AdminUserSummary({
    required this.uid,
    this.displayName = '',
    this.email = '',
    this.role = 'learner',
    this.totalXP = 0,
    this.currentStreak = 0,
    this.lastStudyDate,
    this.isDisabled = false,
  });

  final String uid;
  final String displayName;
  final String email;

  /// `learner` (mặc định) hoặc `admin`.
  final String role;
  final int totalXP;
  final int currentStreak;
  final DateTime? lastStudyDate;
  final bool isDisabled;

  factory AdminUserSummary.fromMap(Map<String, dynamic> map, {required String uid}) {
    final lastStudyRaw = map['lastStudyDate'];
    return AdminUserSummary(
      uid: uid,
      displayName: map['displayName'] is String ? map['displayName'] as String : '',
      email: map['email'] is String ? map['email'] as String : '',
      role: map['role'] == 'admin' ? 'admin' : 'learner',
      totalXP: map['totalXP'] is int ? map['totalXP'] as int : 0,
      currentStreak: map['currentStreak'] is int
          ? map['currentStreak'] as int
          : 0,
      lastStudyDate: lastStudyRaw is DateTime ? lastStudyRaw.toUtc() : null,
      isDisabled: map['isDisabled'] is bool ? map['isDisabled'] as bool : false,
    );
  }

  AdminUserSummary copyWith({bool? isDisabled}) {
    return AdminUserSummary(
      uid: uid,
      displayName: displayName,
      email: email,
      role: role,
      totalXP: totalXP,
      currentStreak: currentStreak,
      lastStudyDate: lastStudyDate,
      isDisabled: isDisabled ?? this.isDisabled,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AdminUserSummary &&
            uid == other.uid &&
            displayName == other.displayName &&
            email == other.email &&
            role == other.role &&
            totalXP == other.totalXP &&
            currentStreak == other.currentStreak &&
            lastStudyDate == other.lastStudyDate &&
            isDisabled == other.isDisabled;
  }

  @override
  int get hashCode => Object.hash(
        uid,
        displayName,
        email,
        role,
        totalXP,
        currentStreak,
        lastStudyDate,
        isDisabled,
      );

  @override
  String toString() =>
      'AdminUserSummary(uid: $uid, displayName: $displayName, role: $role, isDisabled: $isDisabled)';
}
