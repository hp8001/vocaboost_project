import 'package:cloud_firestore/cloud_firestore.dart';

import '../../profile/domain/user_profile.dart';

/// Đọc hồ sơ `users/{uid}` MỚI TRỰC TIẾP từ Firestore (`Source.server`, không
/// cache) để `lastStudyDate`/`currentStreak` phản ánh ngay sau phiên học (P10-5).
class FirestoreProfileReader {
  FirestoreProfileReader({required this.firestore});

  final FirebaseFirestore firestore;

  Future<UserProfile?> fetchFresh(String uid) async {
    final snapshot = await firestore
        .collection('users')
        .doc(uid)
        .get(const GetOptions(source: Source.server));
    if (!snapshot.exists || snapshot.data() == null) return null;
    final raw = Map<String, dynamic>.from(snapshot.data()!);
    final converted = <String, dynamic>{};
    for (final entry in raw.entries) {
      converted[entry.key] = entry.value is Timestamp
          ? (entry.value as Timestamp).toDate()
          : entry.value;
    }
    return UserProfile.fromMap(converted);
  }
}
