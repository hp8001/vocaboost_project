import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/date_utils.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/domain/user_profile_snapshot.dart';

/// Nguồn hồ sơ người dùng — chỉ phụ thuộc Cloud Firestore.
///
/// Tách riêng khỏi [FirebaseAuthRepository] để dễ kiểm thử với
/// FakeFirebaseFirestore và dùng chung cho cả đọc một lần (fetchProfile)
/// lẫn theo dõi realtime (observeProfile).
class FirestoreProfileSource {
  FirestoreProfileSource(this.firestore);

  final FirebaseFirestore firestore;

  static const _timeout = Duration(seconds: 20);

  /// Đọc hồ sơ users/{uid}; null nếu document chưa tồn tại.
  Future<UserProfile?> fetchProfile(String uid) async {
    final doc = await firestore.collection('users').doc(uid).get().timeout(
          _timeout,
          onTimeout: () => throw StateError(
            'Không thể kết nối Firestore (20s) khi đọc hồ sơ.',
          ),
        );
    return _profileFromSnapshot(doc);
  }

  /// Theo dõi hồ sơ users/{uid} theo thời gian thực.
  ///
  /// Document không tồn tại → phát null; tạo/cập nhật doc → phát hồ sơ mới.
  Stream<UserProfileSnapshot> observeProfile(String uid) =>
      firestore.collection('users').doc(uid).snapshots(
        includeMetadataChanges: true,
      ).map((snapshot) => UserProfileSnapshot(
            profile: _profileFromSnapshot(snapshot),
            fromCache: snapshot.metadata.isFromCache,
          ));

  /// Tạo hồ sơ mặc định nếu document chưa tồn tại (tự chữa tài khoản đã có
  /// Auth nhưng thiếu hồ sơ, vd. đăng ký bị gián đoạn giữa chừng).
  Future<void> ensureProfileCreated({
    required String uid,
    required String email,
    String? displayName,
    String? photoUrl,
  }) async {
    final docRef = firestore.collection('users').doc(uid);
    final snapshot = await docRef.get().timeout(
          _timeout,
          onTimeout: () => throw StateError(
            'Không thể kết nối Firestore (20s) khi kiểm tra hồ sơ.',
          ),
        );
    if (snapshot.exists) return;

    final now = DateTime.now().toUtc();
    final rawName = (displayName ?? '').trim();
    final effectiveName = rawName.isEmpty ? 'Người dùng' : rawName;

    await docRef.set(<String, dynamic>{
      'uid': uid,
      'displayName': effectiveName,
      'email': email,
      'photoUrl': photoUrl,
      'role': 'learner',
      'level': 1,
      'totalXP': 0,
      'currentStreak': 0,
      'longestStreak': 0,
      'lastStudyDate': null,
      'weeklyXP': 0,
      'weeklyXPResetAt': nextMondayStartUtc(now),
      'totalWordsLearned': 0,
      'dailyGoal': 10,
      'isDisabled': false,
      'createdAt': now,
    }).timeout(
      _timeout,
      onTimeout: () => throw StateError(
        'Không thể ghi hồ sơ lên Firestore (20s).',
      ),
    );
  }

  /// Chuyển DocumentSnapshot thành [UserProfile]; `null` khi doc không tồn tại.
  ///
  /// Việc chuyển Timestamp → DateTime nằm tập trung tại đây (dùng chung cho
  /// fetchProfile và observeProfile, không sao chép).
  UserProfile? _profileFromSnapshot(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (!snapshot.exists || snapshot.data() == null) return null;
    final data = snapshot.data()!;
    final converted = <String, dynamic>{};
    for (final entry in data.entries) {
      converted[entry.key] = entry.value is Timestamp
          ? (entry.value as Timestamp).toDate()
          : entry.value;
    }
    return UserProfile.fromMap(converted);
  }
}
