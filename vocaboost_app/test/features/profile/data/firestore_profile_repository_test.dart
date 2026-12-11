import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/profile/data/firestore_profile_repository.dart';

Future<void> seedUser(FakeFirebaseFirestore db, String uid) async {
  await db.collection('users').doc(uid).set({
    'uid': uid,
    'displayName': 'Cũ',
    'email': '$uid@example.com',
    'photoUrl': 'https://example.com/a.png',
    'role': 'learner',
    'level': 3,
    'totalXP': 100,
    'currentStreak': 2,
    'longestStreak': 5,
    'lastStudyDate': Timestamp.fromDate(DateTime.utc(2026, 11, 19, 8)),
    'weeklyXP': 10,
    'weeklyXPResetAt': Timestamp.fromDate(DateTime.utc(2026, 11, 23)),
    'totalWordsLearned': 20,
    'dailyGoal': 10,
    'isDisabled': false,
    'createdAt': Timestamp.fromDate(DateTime.utc(2026, 10, 1)),
  });
}

void main() {
  group('FirestoreProfileRepository', () {
    test('updateDisplayName: chỉ đổi displayName, các trường khác nguyên vẹn', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db, 'u1');
      final repo = FirestoreProfileRepository(firestore: db);

      await repo.updateDisplayName('u1', 'Minh');

      final doc = await db.collection('users').doc('u1').get();
      expect(doc.data()!['displayName'], 'Minh');
      expect(doc.data()!['dailyGoal'], 10);
      expect(doc.data()!['email'], 'u1@example.com');
      expect(doc.data()!['role'], 'learner');
      expect(doc.data()!['weeklyXP'], 10);
    });

    test('updateDailyGoal: chỉ đổi dailyGoal, displayName và các trường khác nguyên vẹn', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db, 'u1');
      final repo = FirestoreProfileRepository(firestore: db);

      await repo.updateDailyGoal('u1', 15);

      final doc = await db.collection('users').doc('u1').get();
      expect(doc.data()!['dailyGoal'], 15);
      expect(doc.data()!['displayName'], 'Cũ');
      expect(doc.data()!['email'], 'u1@example.com');
      expect(doc.data()!['isDisabled'], false);
    });

    test('updateDisplayName: hồ sơ thiếu → ném lỗi, KHÔNG tạo doc', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreProfileRepository(firestore: db);

      await expectLater(
        repo.updateDisplayName('missing', 'X'),
        throwsA(isA<FirebaseException>()),
      );

      final doc = await db.collection('users').doc('missing').get();
      expect(doc.exists, isFalse);
    });

    test('updateDailyGoal: hồ sơ thiếu → ném lỗi, KHÔNG tạo doc', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreProfileRepository(firestore: db);

      await expectLater(
        repo.updateDailyGoal('missing', 15),
        throwsA(isA<FirebaseException>()),
      );

      final doc = await db.collection('users').doc('missing').get();
      expect(doc.exists, isFalse);
    });
  });
}
