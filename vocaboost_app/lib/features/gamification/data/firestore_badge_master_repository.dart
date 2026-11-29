import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/badge_definition.dart';

/// Đọc danh sách định nghĩa huy hiệu từ collection công khai `badges_master`.
///
/// Dữ liệu do script seed nạp (Admin SDK); client chỉ đọc (firestore.rules
/// chặn ghi). Nếu một tài liệu thiếu field bắt buộc, `BadgeDefinition.fromMap`
/// ném `FormatException` — writer sẽ coi như đọc lỗi và bỏ phần huy hiệu.
abstract class BadgeMasterRepository {
  Future<List<BadgeDefinition>> fetchAll();
}

class FirestoreBadgeMasterRepository implements BadgeMasterRepository {
  FirestoreBadgeMasterRepository(this.firestore);

  final FirebaseFirestore firestore;

  @override
  Future<List<BadgeDefinition>> fetchAll() async {
    final snapshot = await firestore.collection('badges_master').get();
    final badges = <BadgeDefinition>[];
    for (final doc in snapshot.docs) {
      badges.add(BadgeDefinition.fromMap(Map<String, dynamic>.from(doc.data())));
    }
    return badges;
  }
}
