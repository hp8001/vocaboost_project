import 'package:cloud_firestore/cloud_firestore.dart';

import '../../vocabulary/domain/topic.dart';
import '../domain/admin_topic_repository.dart';

/// Cài đặt Firestore cho [AdminTopicRepository] (A04).
///
/// - Đọc luôn dùng Source.server (không dùng cache offline cho màn admin).
/// - Tạo chủ đề dùng runTransaction để chống ghi đè khi slug đã tồn tại.
/// - Sửa chỉ update đúng các trường cho phép (không id/totalWords).
class FirestoreAdminTopicRepository implements AdminTopicRepository {
  FirestoreAdminTopicRepository(this.firestore);

  final FirebaseFirestore firestore;

  @override
  Future<List<Topic>> fetchTopics() async {
    final snapshot = await firestore
        .collection('topics')
        .orderBy('order')
        .get(const GetOptions(source: Source.server));
    return snapshot.docs.map((doc) => Topic.fromMap(doc.data())).toList();
  }

  @override
  Future<Topic?> fetchTopicById(String topicId) async {
    final doc = await firestore
        .collection('topics')
        .doc(topicId)
        .get(const GetOptions(source: Source.server));
    if (!doc.exists) return null;
    return Topic.fromMap(doc.data()!);
  }

  @override
  Future<void> createTopic(Topic topic) async {
    await firestore.runTransaction((tx) async {
      final ref = firestore.collection('topics').doc(topic.id);
      final existing = await tx.get(ref);
      if (existing.exists) throw TopicSlugExistsException(topic.id);
      tx.set(ref, topic.toMap());
    });
  }

  @override
  Future<void> updateTopic(Topic topic) async {
    // Chỉ đổi các trường cho phép — id/totalWords không thay đổi.
    await firestore.collection('topics').doc(topic.id).update({
      'nameVi': topic.nameVi,
      'nameEn': topic.nameEn,
      'icon': topic.icon,
      'order': topic.order,
      'isActive': topic.isActive,
    });
  }

  @override
  Future<void> setActive({required String topicId, required bool active}) async {
    await firestore.collection('topics').doc(topicId).update({
      'isActive': active,
    });
  }
}
