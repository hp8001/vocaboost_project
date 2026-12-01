import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/gamification/data/leaderboard_repository.dart';

void main() {
  final resetAt = DateTime.utc(2026, 11, 22, 17, 0);

  Future<void> seed(FirebaseFirestore db, List<Map<String, dynamic>> docs) async {
    for (final d in docs) {
      await db.collection('leaderboard').doc(d['uid'] as String).set(d);
    }
  }

  group('FirestoreLeaderboardRepository', () {
    test('orderBy weeklyXP giảm dần + limit 20', () async {
      final db = FakeFirebaseFirestore();
      await seed(db, [
        for (var i = 1; i <= 25; i++)
          {
            'uid': 'u$i',
            'displayName': 'Người $i',
            'photoUrl': null,
            'weeklyXP': i * 10,
            'weeklyXPResetAt': Timestamp.fromDate(resetAt),
          },
      ]);

      final repo = FirestoreLeaderboardRepository(db);
      final entries = await repo.fetchTop20();

      expect(entries.length, 20);
      expect(entries.first.weeklyXP, 250);
      expect(entries.last.weeklyXP, 60);
      for (var i = 1; i < entries.length; i++) {
        expect(entries[i - 1].weeklyXP >= entries[i].weeklyXP, isTrue);
      }
    });

    test('bỏ qua bản ghi hỏng (thiếu trường / sai kiểu), không crash', () async {
      final db = FakeFirebaseFirestore();
      await seed(db, [
        {
          'uid': 'good1',
          'displayName': 'An',
          'weeklyXP': 100,
          'weeklyXPResetAt': Timestamp.fromDate(resetAt),
        },
        {'uid': 'bad1', 'displayName': 'Bình'}, // thiếu weeklyXP/weeklyXPResetAt
        {
          'uid': 'bad2',
          'displayName': 123, // sai kiểu (không ảnh hưởng orderBy weeklyXP)
          'weeklyXP': 50,
          'weeklyXPResetAt': Timestamp.fromDate(resetAt),
        },
        {
          'uid': 'good2',
          'displayName': 'Dũng',
          'weeklyXP': 50,
          'weeklyXPResetAt': Timestamp.fromDate(resetAt),
        },
      ]);

      final repo = FirestoreLeaderboardRepository(db);
      final entries = await repo.fetchTop20();

      expect(entries.length, 2);
      expect(entries.map((e) => e.uid).toSet(), {'good1', 'good2'});
    });

    test('đổi Timestamp → DateTime trước LeaderboardEntry.fromMap', () async {
      final db = FakeFirebaseFirestore();
      await seed(db, [
        {
          'uid': 'u1',
          'displayName': 'An',
          'weeklyXP': 10,
          'weeklyXPResetAt': Timestamp.fromDate(resetAt),
        },
      ]);

      final repo = FirestoreLeaderboardRepository(db);
      final entries = await repo.fetchTop20();

      expect(entries.single.weeklyXPResetAt, resetAt);
    });
  });
}
