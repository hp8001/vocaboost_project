import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/statistics/data/firestore_study_session_reader.dart';

Future<void> seedSession(
  FakeFirebaseFirestore db,
  String uid,
  String id,
  DateTime date, {
  String type = 'learn',
}) async {
  await db.collection('users').doc(uid).collection('sessions').doc(id).set({
    'date': Timestamp.fromDate(date),
    'wordsStudied': 5,
    'correctCount': 4,
    'incorrectCount': 1,
    'xpEarned': 40,
    'durationSeconds': 50,
    'sessionType': type,
  });
}

void main() {
  group('FirestoreStudySessionReader.fetchSince', () {
    test('lấy phiên date >= since (bao gồm biên), sắp xếp tăng dần', () async {
      final db = FakeFirebaseFirestore();
      final since = DateTime.utc(2026, 11, 19, 17, 0); // 00:00 VN 20/11
      // Seed chèn lệch thứ tự để chứng minh reader tự sắp xếp.
      await seedSession(db, 'u1', 's1', since.add(const Duration(hours: 2)));
      await seedSession(db, 'u1', 's2', since);
      await seedSession(db, 'u1', 's3', since.add(const Duration(days: 5)));

      final reader = FirestoreStudySessionReader(firestore: db);
      final result = await reader.fetchSince(uid: 'u1', since: since);

      expect(result, hasLength(3));
      expect(
        result.map((s) => s.date),
        [
          since,
          since.add(const Duration(hours: 2)),
          since.add(const Duration(days: 5)),
        ],
      );
    });

    test('phiên trước since bị loại', () async {
      final db = FakeFirebaseFirestore();
      final since = DateTime.utc(2026, 11, 19, 17, 0);
      await seedSession(
        db,
        'u1',
        's1',
        since.subtract(const Duration(minutes: 1)),
      );

      final reader = FirestoreStudySessionReader(firestore: db);
      final result = await reader.fetchSince(uid: 'u1', since: since);

      expect(result, isEmpty);
    });

    test('giới hạn giữ phiên mới nhất (limit = 500)', () async {
      final db = FakeFirebaseFirestore();
      final base = DateTime.utc(2026, 10, 1, 0, 0);
      for (var i = 0; i <= 500; i++) {
        await seedSession(db, 'u1', 's$i', base.add(Duration(hours: i)));
      }

      final reader = FirestoreStudySessionReader(firestore: db);
      final result = await reader.fetchSince(uid: 'u1', since: base);

      expect(result, hasLength(500));
      // Phiên cũ nhất (index 0) bị cắt; phần còn lại tăng dần.
      expect(result.first.date, base.add(const Duration(hours: 1)));
      expect(result.last.date, base.add(const Duration(hours: 500)));
    });

    test('bản ghi sai định dạng bị bỏ qua, không crash', () async {
      final db = FakeFirebaseFirestore();
      final since = DateTime.utc(2026, 11, 19, 17, 0);
      await seedSession(db, 'u1', 'ok1', since);
      await db.collection('users').doc('u1').collection('sessions').doc('bad').set({
        'date': Timestamp.fromDate(since),
        'sessionType': 'learn',
        // Thiếu wordsStudied/correctCount/... → không phân tích được.
      });

      final reader = FirestoreStudySessionReader(firestore: db);
      final result = await reader.fetchSince(uid: 'u1', since: since);

      expect(result, hasLength(1));
      expect(result.single.sessionType, 'learn');
    });
  });

  group('FirestoreStudySessionReader.fetchFirstSessionDate', () {
    test('trả phiên sớm nhất trong toàn bộ lịch sử', () async {
      final db = FakeFirebaseFirestore();
      await seedSession(db, 'u1', 's1', DateTime.utc(2026, 10, 1, 8, 0));
      await seedSession(db, 'u1', 's2', DateTime.utc(2026, 11, 1, 8, 0));

      final reader = FirestoreStudySessionReader(firestore: db);
      final first = await reader.fetchFirstSessionDate(uid: 'u1');

      expect(first, DateTime.utc(2026, 10, 1, 8, 0));
    });

    test('rỗng → null', () async {
      final db = FakeFirebaseFirestore();
      final reader = FirestoreStudySessionReader(firestore: db);
      expect(await reader.fetchFirstSessionDate(uid: 'u1'), isNull);
    });

    test('bản ghi đầu sai định dạng → null (không crash)', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('u1').collection('sessions').doc('bad').set({
        'date': Timestamp.fromDate(DateTime.utc(2026, 10, 1, 8, 0)),
        'sessionType': 'learn',
      });

      final reader = FirestoreStudySessionReader(firestore: db);
      expect(await reader.fetchFirstSessionDate(uid: 'u1'), isNull);
    });
  });
}
