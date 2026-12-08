import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/data/firestore_progress_repository.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';

WordProgress makeProgress({
  String wordId = 'w1',
  String topicId = 'family',
  String state = 'review',
}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3.2,
      difficulty: 6.1,
      nextReviewDate: DateTime.utc(2026, 11, 27, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 20, 8, 0),
      totalReviews: 3,
      correctReviews: 2,
      state: state,
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: false,
      lastPronunciationConfidence: 0.9,
    );

void main() {
  group('FirestoreProgressRepository', () {
    test('save rồi fetchByTopic đọc lại đúng (round-trip UTC↔Timestamp)', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreProgressRepository(firestore: db);
      final progress = makeProgress();

      await repo.save(uid: 'u1', progress: progress);

      final fetched = await repo.fetchByTopic(uid: 'u1', topicId: 'family');
      expect(fetched, hasLength(1));
      final restored = fetched['w1'];
      expect(restored, isNotNull);
      expect(restored!.wordId, 'w1');
      expect(restored.topicId, 'family');
      expect(restored.stability, 3.2);
      expect(restored.difficulty, 6.1);
      expect(restored.nextReviewDate, DateTime.utc(2026, 11, 27, 8, 0));
      expect(restored.nextReviewDate.isUtc, isTrue);
      expect(restored.lastReviewDate, DateTime.utc(2026, 11, 20, 8, 0));
      expect(restored.totalReviews, 3);
      expect(restored.correctReviews, 2);
      expect(restored.state, 'review');
      expect(restored.lastRating, 3);
      expect(restored.pronunciationBestScore, 80.0);
      expect(restored.isWeak, isFalse);
      expect(restored.lastPronunciationConfidence, 0.9);
    });

    test('fetchByTopic chỉ trả các doc cùng topicId', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreProgressRepository(firestore: db);
      await repo.save(
        uid: 'u1',
        progress: makeProgress(wordId: 'w1', topicId: 'family'),
      );
      await repo.save(
        uid: 'u1',
        progress: makeProgress(wordId: 'w2', topicId: 'travel'),
      );

      final family = await repo.fetchByTopic(uid: 'u1', topicId: 'family');
      expect(family.keys, ['w1']);

      final travel = await repo.fetchByTopic(uid: 'u1', topicId: 'travel');
      expect(travel.keys, ['w2']);
    });

    test('bỏ qua bản ghi state lạ và doc sai định dạng (không crash)', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreProgressRepository(firestore: db);

      await db
          .collection('users')
          .doc('u1')
          .collection('word_progress')
          .doc('bad-state')
          .set({
        'topicId': 'family',
        'stability': 1.0,
        'difficulty': 5.0,
        'nextReviewDate': Timestamp.fromDate(DateTime.utc(2026, 12, 1)),
        'totalReviews': 1,
        'correctReviews': 0,
        'state': 'new',
        'lastRating': 3,
        'pronunciationBestScore': 0.0,
        'isWeak': false,
      });

      await db
          .collection('users')
          .doc('u1')
          .collection('word_progress')
          .doc('malformed')
          .set({
        'topicId': 'family',
        'state': 'review',
        // Thiếu nhiều field bắt buộc → FormatException.
      });

      final fetched = await repo.fetchByTopic(uid: 'u1', topicId: 'family');
      expect(fetched, isEmpty);
    });

    test('đọc doc đã ghi bằng Timestamp (mô phỏng dữ liệu thật)', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreProgressRepository(firestore: db);

      await db
          .collection('users')
          .doc('u1')
          .collection('word_progress')
          .doc('w1')
          .set({
        'wordId': 'w1',
        'topicId': 'family',
        'stability': 5.0,
        'difficulty': 4.5,
        'nextReviewDate': Timestamp.fromDate(DateTime.utc(2026, 12, 5)),
        'lastReviewDate': Timestamp.fromDate(DateTime.utc(2026, 11, 25)),
        'totalReviews': 5,
        'correctReviews': 5,
        'state': 'review',
        'lastRating': 4,
        'pronunciationBestScore': 95.0,
        'isWeak': false,
        'lastPronunciationConfidence': 0.95,
      });

      final fetched = await repo.fetchByTopic(uid: 'u1', topicId: 'family');
      expect(fetched, hasLength(1));
      expect(fetched['w1']!.nextReviewDate, DateTime.utc(2026, 12, 5));
      expect(fetched['w1']!.lastReviewDate, DateTime.utc(2026, 11, 25));
      expect(fetched['w1']!.state, 'review');
    });

    test('savePronunciation chỉ cập nhật 2 trường, giữ nguyên trường FSRS', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreProgressRepository(firestore: db);
      await repo.save(uid: 'u1', progress: makeProgress());

      await repo.savePronunciation(
        uid: 'u1',
        wordId: 'w1',
        bestScore: 95.0,
        confidence: 0.95,
      );

      final data = (await db
              .collection('users')
              .doc('u1')
              .collection('word_progress')
              .doc('w1')
              .get())
          .data()!;
      expect(data['pronunciationBestScore'], 95.0);
      expect(data['lastPronunciationConfidence'], 0.95);
      // Các trường FSRS phải còn nguyên.
      expect(data['stability'], 3.2);
      expect(data['difficulty'], 6.1);
      expect(data['totalReviews'], 3);
      expect(data['correctReviews'], 2);
      expect(data['state'], 'review');
      expect(data['lastRating'], 3);
      expect(data['isWeak'], false);
      expect(
        (data['nextReviewDate'] as Timestamp).toDate().toUtc(),
        DateTime.utc(2026, 11, 27, 8, 0),
      );
    });

    test('savePronunciation với confidence null KHÔNG ghi đè lastPronunciationConfidence', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreProgressRepository(firestore: db);
      await repo.save(uid: 'u1', progress: makeProgress()); // confidence cũ 0.9

      await repo.savePronunciation(
        uid: 'u1',
        wordId: 'w1',
        bestScore: 90.0,
        confidence: null,
      );

      final data = (await db
              .collection('users')
              .doc('u1')
              .collection('word_progress')
              .doc('w1')
              .get())
          .data()!;
      expect(data['pronunciationBestScore'], 90.0);
      expect(data['lastPronunciationConfidence'], 0.9); // giữ nguyên giá trị cũ
    });
  });
}
