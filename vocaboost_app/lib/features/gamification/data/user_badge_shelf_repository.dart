import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/user_badge.dart';

/// Đọc/ghi danh sách huy hiệu người dùng (users/{uid}/badges) cho màn
/// Huy hiệu. Tách riêng khỏi [UserBadgeRepository] (chỉ trả tập id) để
/// không làm vỡ các fake trong test cũ.
abstract class UserBadgeShelfRepository {
  Future<List<UserBadge>> fetchAll(String uid);

  /// Chỉ cập nhật trường notified (không đụng badgeId/earnedAt), qua một WriteBatch.
  Future<void> markNotified(String uid, List<String> badgeIds);
}

class FirestoreUserBadgeShelfRepository implements UserBadgeShelfRepository {
  FirestoreUserBadgeShelfRepository(this.firestore);

  final FirebaseFirestore firestore;

  @override
  Future<List<UserBadge>> fetchAll(String uid) async {
    final snapshot = await firestore
        .collection('users')
        .doc(uid)
        .collection('badges')
        .get();
    final badges = <UserBadge>[];
    for (final doc in snapshot.docs) {
      try {
        final map = Map<String, dynamic>.from(doc.data());
        // Đổi Timestamp → DateTime TRƯỚC khi vào UserBadge.fromMap (model domain
        // thuần không biết Timestamp của cloud_firestore).
        final earnedAt = map['earnedAt'];
        if (earnedAt is Timestamp) {
          map['earnedAt'] = earnedAt.toDate();
        }
        badges.add(UserBadge.fromMap(map));
      } catch (_) {
        // Bỏ qua từng tài liệu hỏng — bắt rộng mọi loại lỗi của bản ghi.
      }
    }
    return badges;
  }

  @override
  Future<void> markNotified(String uid, List<String> badgeIds) async {
    if (badgeIds.isEmpty) return;
    final batch = firestore.batch();
    for (final badgeId in badgeIds) {
      batch.update(
        firestore
            .collection('users')
            .doc(uid)
            .collection('badges')
            .doc(badgeId),
        {'notified': true},
      );
    }
    await batch.commit();
  }
}
