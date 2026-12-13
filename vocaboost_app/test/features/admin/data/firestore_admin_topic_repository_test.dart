import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/admin/data/firestore_admin_topic_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_topic_repository.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';

Topic _topic({
  String id = 'family',
  String nameVi = 'Gia đình',
  String nameEn = 'Family',
  String icon = '👨‍👩‍👧‍👦',
  int totalWords = 0,
  int order = 1,
  bool isActive = true,
}) =>
    Topic(
      id: id,
      nameVi: nameVi,
      nameEn: nameEn,
      icon: icon,
      totalWords: totalWords,
      order: order,
      isActive: isActive,
    );

Future<void> _seed(FakeFirebaseFirestore db, Topic t) =>
    db.collection('topics').doc(t.id).set(t.toMap());

void main() {
  group('FirestoreAdminTopicRepository.fetchTopics', () {
    test('sắp xếp theo order tăng dần, kể cả chủ đề ẩn', () async {
      final db = FakeFirebaseFirestore();
      await _seed(db, _topic(id: 'a', nameVi: 'A', order: 3));
      await _seed(db, _topic(id: 'b', nameVi: 'B', order: 1, isActive: false));
      await _seed(db, _topic(id: 'c', nameVi: 'C', order: 2));

      final topics = await FirestoreAdminTopicRepository(db).fetchTopics();
      expect(topics.map((t) => t.id).toList(), ['b', 'c', 'a']);
      expect(topics[0].isActive, isFalse);
    });

    test('đọc đủ các field', () async {
      final db = FakeFirebaseFirestore();
      final t = _topic(totalWords: 10, order: 1);
      await _seed(db, t);
      expect(await FirestoreAdminTopicRepository(db).fetchTopics(), [t]);
    });
  });

  group('FirestoreAdminTopicRepository.fetchTopicById', () {
    test('trả về null khi không tồn tại', () async {
      final db = FakeFirebaseFirestore();
      expect(await FirestoreAdminTopicRepository(db).fetchTopicById('missing'), isNull);
    });

    test('trả về chủ đề khi tồn tại', () async {
      final db = FakeFirebaseFirestore();
      await _seed(db, _topic(id: 'family'));
      final t = await FirestoreAdminTopicRepository(db).fetchTopicById('family');
      expect(t?.id, 'family');
      expect(t?.nameVi, 'Gia đình');
    });
  });

  group('FirestoreAdminTopicRepository.createTopic', () {
    test('tạo doc với id = slug và đủ map (kèm id, totalWords=0)', () async {
      final db = FakeFirebaseFirestore();
      await FirestoreAdminTopicRepository(db).createTopic(
        _topic(id: 'family', isActive: false),
      );
      final snap = await db.collection('topics').doc('family').get();
      expect(snap.exists, isTrue);
      final data = snap.data()!;
      expect(data['id'], 'family');
      expect(data['nameVi'], 'Gia đình');
      expect(data['totalWords'], 0);
      expect(data['isActive'], isFalse);
    });

    test('trùng slug → ném TopicSlugExistsException và KHÔNG ghi đè', () async {
      final db = FakeFirebaseFirestore();
      await _seed(db, _topic(id: 'family', nameVi: 'Cũ', totalWords: 5));
      final duplicate = _topic(id: 'family', nameVi: 'Mới', order: 9, isActive: false);

      await expectLater(
        FirestoreAdminTopicRepository(db).createTopic(duplicate),
        throwsA(isA<TopicSlugExistsException>()),
      );

      final snap = await db.collection('topics').doc('family').get();
      expect(snap.data()!['nameVi'], 'Cũ');
      expect(snap.data()!['totalWords'], 5);
    });
  });

  group('FirestoreAdminTopicRepository.updateTopic', () {
    test('chỉ đổi nameVi/nameEn/icon/order/isActive; id và totalWords giữ nguyên',
        () async {
      final db = FakeFirebaseFirestore();
      await _seed(db, _topic(id: 'family', totalWords: 7));

      await FirestoreAdminTopicRepository(db).updateTopic(
        _topic(
          id: 'family',
          nameVi: 'Mới',
          nameEn: 'Household',
          icon: 'y',
          totalWords: 999,
          order: 2,
          isActive: false,
        ),
      );

      final data = (await db.collection('topics').doc('family').get()).data()!;
      expect(data['id'], 'family');
      expect(data['nameVi'], 'Mới');
      expect(data['nameEn'], 'Household');
      expect(data['icon'], 'y');
      expect(data['order'], 2);
      expect(data['isActive'], isFalse);
      expect(data['totalWords'], 7); // totalWords không đổi
    });

    test('sửa nameEn không đổi doc id, không tạo doc mới', () async {
      final db = FakeFirebaseFirestore();
      await _seed(db, _topic(id: 'family'));

      await FirestoreAdminTopicRepository(db).updateTopic(
        _topic(id: 'family', nameEn: 'Family Members'),
      );

      final snap = await db.collection('topics').doc('family').get();
      expect(snap.exists, isTrue);
      expect(snap.data()!['nameEn'], 'Family Members');
      final didCreateNew = await db.collection('topics').doc('family_members').get();
      expect(didCreateNew.exists, isFalse);
      final all = await db.collection('topics').get();
      expect(all.docs, hasLength(1));
    });
  });

  group('FirestoreAdminTopicRepository.setActive', () {
    test('chỉ đổi isActive, các trường khác nguyên vẹn', () async {
      final db = FakeFirebaseFirestore();
      await _seed(db, _topic(id: 'family', totalWords: 3));

      await FirestoreAdminTopicRepository(db).setActive(
        topicId: 'family',
        active: false,
      );

      final data = (await db.collection('topics').doc('family').get()).data()!;
      expect(data['isActive'], isFalse);
      expect(data['nameEn'], 'Family');
      expect(data['totalWords'], 3);
      expect(data['order'], 1);
    });
  });
}
