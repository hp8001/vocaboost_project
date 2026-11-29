import 'package:cloud_firestore/cloud_firestore.dart';

/// Đọc tập id huy hiệu đã có của một người dùng (`users/{uid}/badges`).
///
/// Vì id tài liệu của collection con chính là `badgeId` (badge slug), chỉ cần
/// trả về tập id tài liệu — không cần parse nội dung (nếu cần full doc, dùng
/// `UserBadge.fromMap`).
abstract class UserBadgeRepository {
  Future<Set<String>> fetchOwnedIds(String uid);
}

class FirestoreUserBadgeRepository implements UserBadgeRepository {
  FirestoreUserBadgeRepository(this.firestore);

  final FirebaseFirestore firestore;

  @override
  Future<Set<String>> fetchOwnedIds(String uid) async {
    final snapshot = await firestore
        .collection('users')
        .doc(uid)
        .collection('badges')
        .get();
    return {for (final doc in snapshot.docs) doc.id};
  }
}
