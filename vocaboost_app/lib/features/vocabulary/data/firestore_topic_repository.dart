import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/topic.dart';
import '../domain/topic_repository.dart';

/// Cài đặt [TopicRepository] trên Cloud Firestore.
///
/// - Luôn truy vấn kèm `where('isActive', isEqualTo: true)` (rules không tự lọc).
/// - Sắp xếp theo `order` ở phía Dart: dữ liệu nhỏ (~10 chủ đề) nên tránh
///   tạo composite index (isActive + order) trên Firestore.
class FirestoreTopicRepository implements TopicRepository {
  FirestoreTopicRepository({required this.firestore});

  final FirebaseFirestore firestore;

  @override
  Future<List<Topic>> fetchActiveTopics() async {
    final snapshot = await firestore
        .collection('topics')
        .where('isActive', isEqualTo: true)
        .get();

    final topics = snapshot.docs
        .map((doc) => Topic.fromMap({...doc.data(), 'id': doc.id}))
        .toList();
    topics.sort((a, b) => a.order.compareTo(b.order));
    return topics;
  }

  @override
  Future<Topic?> fetchTopicById(String id) async {
    final doc = await firestore.collection('topics').doc(id).get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return Topic.fromMap({...data, 'id': doc.id});
  }
}
