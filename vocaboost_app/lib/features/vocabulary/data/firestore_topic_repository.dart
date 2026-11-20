import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/offline_data_policy.dart';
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

    // Rỗng + fromCache ⇒ offline chưa có dữ liệu → báo lỗi miền thay vì
    // trả danh sách rỗng (phân biệt với "rỗng thật" từ server).
    ensureAvailable(
      isEmpty: snapshot.docs.isEmpty,
      fromCache: snapshot.metadata.isFromCache,
    );

    final topics = snapshot.docs
        .map((doc) => Topic.fromMap({...doc.data(), 'id': doc.id}))
        .toList();
    topics.sort((a, b) => a.order.compareTo(b.order));
    return topics;
  }

  @override
  Future<Topic?> fetchTopicById(String id) async {
    try {
      final doc = await firestore.collection('topics').doc(id).get();
      if (!doc.exists) {
        ensureAvailable(isEmpty: true, fromCache: doc.metadata.isFromCache);
        return null;
      }
      final data = doc.data();
      if (data == null) return null;
      return Topic.fromMap({...data, 'id': doc.id});
    } on FirebaseException catch (e) {
      if (isOfflineErrorCode(e.code)) {
        throw const OfflineDataUnavailableException();
      }
      rethrow;
    }
  }

  @override
  Future<void> prefetchActiveTopics() async {
    await firestore
        .collection('topics')
        .where('isActive', isEqualTo: true)
        .get(const GetOptions(source: Source.server));
  }
}
