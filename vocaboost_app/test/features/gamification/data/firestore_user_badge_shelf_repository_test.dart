import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/gamification/data/user_badge_shelf_repository.dart';

void main() {
  group('FirestoreUserBadgeShelfRepository', () {
    test('fetchAll đổi Timestamp → DateTime và trả List<UserBadge>', () async {
      final firestore = FakeFirebaseFirestore();
      final col = firestore.collection('users').doc('u1').collection('badges');
      await col.doc('words_10').set({
        'badgeId': 'words_10',
        'earnedAt': Timestamp.fromDate(DateTime.utc(2026, 11, 29, 18)),
        'notified': false,
      });
      await col.doc('streak_7').set({
        'badgeId': 'streak_7',
        'earnedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 1, 9)),
        'notified': true,
      });

      final repo = FirestoreUserBadgeShelfRepository(firestore);
      final badges = await repo.fetchAll('u1');

      expect(badges.length, 2);
      final first = badges.firstWhere((b) => b.badgeId == 'words_10');
      expect(first.earnedAt, DateTime.utc(2026, 11, 29, 18));
      expect(first.notified, isFalse);
    });

    test('tài liệu hỏng bị bỏ qua từng cái, không crash', () async {
      final firestore = FakeFirebaseFirestore();
      final col = firestore.collection('users').doc('u1').collection('badges');
      await col.doc('good').set({
        'badgeId': 'good',
        'earnedAt': Timestamp.fromDate(DateTime.utc(2026, 11, 1)),
        'notified': false,
      });
      await col.doc('missing_field').set({'badgeId': 'missing_field'});
      await col.doc('wrong_type').set({
        'badgeId': 'wrong_type',
        'earnedAt': 'không phải timestamp',
        'notified': false,
      });

      final repo = FirestoreUserBadgeShelfRepository(firestore);
      final badges = await repo.fetchAll('u1');
      expect(badges.length, 1);
      expect(badges.single.badgeId, 'good');
    });

    test('markNotified chỉ đổi notified, không đụng các trường khác', () async {
      final firestore = FakeFirebaseFirestore();
      final doc = firestore
          .collection('users')
          .doc('u1')
          .collection('badges')
          .doc('words_10');
      await doc.set({
        'badgeId': 'words_10',
        'earnedAt': Timestamp.fromDate(DateTime.utc(2026, 11, 29, 18)),
        'notified': false,
      });

      final repo = FirestoreUserBadgeShelfRepository(firestore);
      await repo.markNotified('u1', ['words_10']);

      final snapshot = await doc.get();
      final data = snapshot.data()!;
      expect(data['notified'], isTrue);
      expect(data['badgeId'], 'words_10');
      expect(data['earnedAt'],
          Timestamp.fromDate(DateTime.utc(2026, 11, 29, 18)));
    });

    test('markNotified với danh sách rỗng là no-op', () async {
      final firestore = FakeFirebaseFirestore();
      final repo = FirestoreUserBadgeShelfRepository(firestore);
      await repo.markNotified('u1', const []);
    });
  });

  // LƯU Ý: fake_cloud_firestore KHÔNG áp dụng firestore.rules — các test trên
  // không chứng minh quy tắc bảo mật (chủ tài khoản được update notified).
}
