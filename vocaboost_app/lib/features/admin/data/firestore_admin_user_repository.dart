import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/admin_constants.dart';
import '../domain/admin_user_repository.dart';
import '../domain/admin_user_summary.dart';

class FirestoreAdminUserRepository implements AdminUserRepository {
  FirestoreAdminUserRepository(this.firestore);

  final FirebaseFirestore firestore;

  @override
  Future<List<AdminUserSummary>> fetchUsers() async {
    final snapshot = await firestore
        .collection('users')
        .orderBy('createdAt', descending: true)
        .limit(AdminConstants.userListLimit)
        .get(const GetOptions(source: Source.server));

    // Parse KHOAN DUNG từng doc — một doc thiếu/sai trường không bao giờ
    // làm hỏng danh sách (uid luôn lấy từ doc.id).
    return snapshot.docs
        .map(
          (doc) => AdminUserSummary.fromMap(
            _converted(doc.data()),
            uid: doc.id,
          ),
        )
        .toList();
  }

  @override
  Future<void> setDisabled({required String uid, required bool disabled}) async {
    // Chỉ đổi đúng một trường isDisabled (firestore.rules: admin chỉ được
    // update affectedKeys().hasOnly(['isDisabled'])).
    await firestore.collection('users').doc(uid).update({
      'isDisabled': disabled,
    });
  }

  /// Chuyển mọi Timestamp thành DateTime trước khi parse (domain thuần Dart).
  Map<String, dynamic> _converted(Map<String, dynamic> data) {
    return {
      for (final entry in data.entries)
        entry.key: entry.value is Timestamp
            ? (entry.value as Timestamp).toDate()
            : entry.value,
    };
  }
}
