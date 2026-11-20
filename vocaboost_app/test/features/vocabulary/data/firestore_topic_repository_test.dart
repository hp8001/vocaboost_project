import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/vocabulary/data/firestore_topic_repository.dart';

void main() {
  group('FirestoreTopicRepository', () {
    test('fetchActiveTopics chỉ trả topic isActive=true và sắp theo order', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('topics').doc('family').set(const {
        'id': 'family',
        'nameVi': 'Gia đình',
        'nameEn': 'Family',
        'icon': '👨‍👩‍👧‍👦',
        'totalWords': 10,
        'order': 1,
        'isActive': true,
      });
      await db.collection('topics').doc('travel').set(const {
        'id': 'travel',
        'nameVi': 'Du lịch',
        'nameEn': 'Travel',
        'icon': '✈️',
        'totalWords': 10,
        'order': 3,
        'isActive': true,
      });
      await db.collection('topics').doc('hidden').set(const {
        'id': 'hidden',
        'nameVi': 'Chủ đề ẩn',
        'nameEn': 'Hidden',
        'icon': '🔒',
        'totalWords': 5,
        'order': 0,
        'isActive': false,
      });

      final repo = FirestoreTopicRepository(firestore: db);
      final topics = await repo.fetchActiveTopics();

      expect(topics.map((t) => t.id), const ['family', 'travel']);
    });

    test('fetchTopicById trả đúng topic khi tồn tại', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('topics').doc('family').set(const {
        'id': 'family',
        'nameVi': 'Gia đình',
        'nameEn': 'Family',
        'icon': '👨‍👩‍👧‍👦',
        'totalWords': 10,
        'order': 1,
        'isActive': true,
      });

      final repo = FirestoreTopicRepository(firestore: db);
      final topic = await repo.fetchTopicById('family');

      expect(topic, isNotNull);
      expect(topic!.nameVi, 'Gia đình');
      expect(topic.totalWords, 10);
    });

    test('fetchTopicById trả null khi document không tồn tại', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreTopicRepository(firestore: db);

      expect(await repo.fetchTopicById('missing'), isNull);
    });

    test('fetchActiveTopics trả rỗng thật khi fromCache=false', () async {
      // FakeFirebaseFirestore 4.5.0 luôn sinh SnapshotMetadata.isFromCache=false
      // (không mô phỏng offline cache) nên nhánh "rỗng + fromCache=true → ném
      // OfflineDataUnavailableException" không test được bằng fake; độ phủ bằng
      // unit test hàm thuần ensureAvailable + kiểm thủ công trên máy thật.
      final db = FakeFirebaseFirestore();
      final repo = FirestoreTopicRepository(firestore: db);

      final topics = await repo.fetchActiveTopics();

      expect(topics, isEmpty);
    });
  });
}
