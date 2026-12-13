import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/core/utils/date_utils.dart';
import 'package:vocaboost_app/features/admin/data/firestore_admin_stats_repository.dart';

final fixedNow = DateTime.utc(2026, 11, 28, 2, 0, 0); // 09:00 VN
final startToday = startOfVietnamDayUtc(fixedNow);

Future<void> _seedUser(
  FakeFirebaseFirestore db,
  String uid, {
  DateTime? lastStudyDate,
}) async {
  await db.collection('users').doc(uid).set({
    'uid': uid,
    'createdAt': DateTime.utc(2026, 1, 1),
    'lastStudyDate': lastStudyDate,
  });
}

void main() {
  group('FirestoreAdminStatsRepository.fetchOverview', () {
    test('đếm users và vocabularies (kể cả đang ẩn)', () async {
      final db = FakeFirebaseFirestore();
      await _seedUser(db, 'u1');
      await _seedUser(db, 'u2');
      await db.collection('vocabularies').doc('w1').set({
        'word': 'a',
        'isActive': true,
      });
      await db.collection('vocabularies').doc('w2').set({
        'word': 'b',
        'isActive': false,
      });
      final overview = await FirestoreAdminStatsRepository(db).fetchOverview(now: fixedNow);
      expect(overview.totalUsers, 2);
      expect(overview.totalVocabularies, 2);
    });

    test('hoạt động hôm nay: biên đúng đầu ngày UTC+7', () async {
      final db = FakeFirebaseFirestore();
      await _seedUser(db, 'before', lastStudyDate: startToday.subtract(const Duration(seconds: 1)));
      await _seedUser(db, 'exact', lastStudyDate: startToday);
      await _seedUser(db, 'later', lastStudyDate: fixedNow);
      await _seedUser(db, 'old', lastStudyDate: DateTime.utc(2026, 10, 1));
      final overview = await FirestoreAdminStatsRepository(db).fetchOverview(now: fixedNow);
      expect(overview.activeToday, 2); // exact + later
    });

    test('mọi thứ rỗng → 0 (giá trị hợp lệ)', () async {
      final db = FakeFirebaseFirestore();
      final overview = await FirestoreAdminStatsRepository(db).fetchOverview(now: fixedNow);
      expect(overview.totalUsers, 0);
      expect(overview.totalVocabularies, 0);
      expect(overview.activeToday, 0);
    });

    test('dùng đúng now được truyền vào truy vấn', () async {
      final db = FakeFirebaseFirestore();
      final otherNow = DateTime.utc(2026, 12, 1, 1, 0, 0);
      await _seedUser(db, 'u1', lastStudyDate: startOfVietnamDayUtc(otherNow));
      final overview = await FirestoreAdminStatsRepository(db).fetchOverview(now: otherNow);
      expect(overview.activeToday, 1);
    });
  });
}
