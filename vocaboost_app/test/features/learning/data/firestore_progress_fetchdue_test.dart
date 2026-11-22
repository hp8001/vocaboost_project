import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/data/firestore_progress_repository.dart';

Future<void> seed(
  FakeFirebaseFirestore db,
  String uid,
  String id, {
  required DateTime next,
  String state = 'review',
}) async {
  await db.collection('users').doc(uid).collection('word_progress').doc(id).set({
    'topicId': 'family',
    'stability': 3.0,
    'difficulty': 5.0,
    'nextReviewDate': Timestamp.fromDate(next),
    'lastReviewDate': Timestamp.fromDate(DateTime.utc(2026, 11, 19, 8, 0)),
    'totalReviews': 2,
    'correctReviews': 1,
    'state': state,
    'lastRating': 3,
    'pronunciationBestScore': 80.0,
    'isWeak': false,
    'lastPronunciationConfidence': 0.9,
  });
}

void main() {
  group('FirestoreProgressRepository.fetchDue', () {
    test('lấy cả nextReviewDate == now, loại tương lai, sắp tăng dần', () async {
      final db = FakeFirebaseFirestore();
      final now = DateTime.utc(2026, 11, 20, 8, 0);
      await seed(db, 'u1', 'w1', next: DateTime.utc(2026, 11, 19, 8, 0));
      await seed(db, 'u1', 'w2', next: now);
      await seed(db, 'u1', 'w3', next: DateTime.utc(2026, 11, 21, 8, 0));

      final repo = FirestoreProgressRepository(firestore: db);
      final due = await repo.fetchDue(uid: 'u1', now: now);

      expect(due.map((p) => p.wordId), ['w1', 'w2']);
    });

    test('bỏ qua state lạ / malformed và chỉ đọc đúng uid', () async {
      final db = FakeFirebaseFirestore();
      final now = DateTime.utc(2026, 11, 20, 8, 0);
      await seed(db, 'u1', 'w1', next: DateTime.utc(2026, 11, 19, 8, 0));
      await seed(db, 'u1', 'bad',
          next: DateTime.utc(2026, 11, 19, 8, 0), state: 'new');
      await db.collection('users').doc('u1').collection('word_progress').doc('malformed').set({
        'topicId': 'family',
        'state': 'review',
        'nextReviewDate': Timestamp.fromDate(DateTime.utc(2026, 11, 19, 8, 0)),
      });
      await seed(db, 'u2', 'other', next: DateTime.utc(2026, 11, 19, 8, 0));

      final repo = FirestoreProgressRepository(firestore: db);
      final due = await repo.fetchDue(uid: 'u1', now: now);

      expect(due.map((p) => p.wordId), ['w1']);
    });
  });
}
