import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/core/constants/admin_constants.dart';
import 'package:vocaboost_app/features/admin/data/firestore_admin_user_repository.dart';

Map<String, dynamic> _norm(Map<String, dynamic> data) => {
      for (final e in data.entries)
        e.key: e.value is Timestamp
            ? (e.value as Timestamp).toDate()
            : e.value,
    };

Future<void> _seedUser(
  FakeFirebaseFirestore db,
  String uid, {
  DateTime? createdAt,
  Map<String, dynamic>? extra,
}) async {
  await db.collection('users').doc(uid).set({
    'uid': uid,
    'displayName': 'Người $uid',
    'email': '$uid@example.com',
    'role': 'learner',
    'totalXP': 10,
    'currentStreak': 1,
    'lastStudyDate': DateTime.utc(2026, 11, 1),
    'isDisabled': false,
    'createdAt': createdAt ?? DateTime.utc(2026, 1, 1),
    ...?extra,
  });
}

void main() {
  group('FirestoreAdminUserRepository.fetchUsers', () {
    test('sắp xếp createdAt giảm dần', () async {
      final db = FakeFirebaseFirestore();
      await _seedUser(db, 'a', createdAt: DateTime.utc(2026, 1, 1));
      await _seedUser(db, 'b', createdAt: DateTime.utc(2026, 3, 1));
      await _seedUser(db, 'c', createdAt: DateTime.utc(2026, 2, 1));
      final users = await FirestoreAdminUserRepository(db).fetchUsers();
      expect(users.map((u) => u.uid).toList(), ['b', 'c', 'a']);
    });

    test('giới hạn đúng AdminConstants.userListLimit', () async {
      final db = FakeFirebaseFirestore();
      for (var i = 0; i < AdminConstants.userListLimit + 5; i++) {
        await _seedUser(
          db,
          'u$i',
          createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)),
        );
      }
      final users = await FirestoreAdminUserRepository(db).fetchUsers();
      expect(users, hasLength(AdminConstants.userListLimit));
    });

    test('doc thiếu trường vẫn xuất hiện trong danh sách với giá trị mặc định',
        () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('incomplete').set({
        'createdAt': DateTime.utc(2026, 6, 1),
      });
      await _seedUser(db, 'full', createdAt: DateTime.utc(2026, 1, 1));
      final users = await FirestoreAdminUserRepository(db).fetchUsers();
      expect(users.map((u) => u.uid), contains('incomplete'));
      final inc = users.firstWhere((u) => u.uid == 'incomplete');
      expect(inc.displayName, '');
      expect(inc.email, '');
      expect(inc.role, 'learner');
      expect(inc.totalXP, 0);
      expect(inc.currentStreak, 0);
      expect(inc.lastStudyDate, isNull);
      expect(inc.isDisabled, isFalse);
    });

    test('collection rỗng → danh sách rỗng', () async {
      final db = FakeFirebaseFirestore();
      expect(await FirestoreAdminUserRepository(db).fetchUsers(), isEmpty);
    });
  });

  group('FirestoreAdminUserRepository.setDisabled', () {
    test('chỉ đổi isDisabled, các trường khác nguyên vẹn', () async {
      final db = FakeFirebaseFirestore();
      await _seedUser(db, 'u1');
      await FirestoreAdminUserRepository(db).setDisabled(uid: 'u1', disabled: true);
      final snap = await db.collection('users').doc('u1').get();
      final data = _norm(snap.data()!);
      expect(data['isDisabled'], isTrue);
      expect(data['displayName'], 'Người u1');
      expect(data['email'], 'u1@example.com');
      expect(data['role'], 'learner');
      expect(data['totalXP'], 10);
      expect(data['currentStreak'], 1);
      expect(
        (data['createdAt'] as DateTime).toUtc(),
        DateTime.utc(2026, 1, 1),
      );
    });

    test('mở khóa: isDisabled = false', () async {
      final db = FakeFirebaseFirestore();
      await _seedUser(db, 'u1');
      await db.collection('users').doc('u1').update({'isDisabled': true});
      await FirestoreAdminUserRepository(db).setDisabled(uid: 'u1', disabled: false);
      final snap = await db.collection('users').doc('u1').get();
      expect(snap.data()!['isDisabled'], isFalse);
    });

    test('không đổi người dùng khác', () async {
      final db = FakeFirebaseFirestore();
      await _seedUser(db, 'u1');
      await _seedUser(db, 'u2');
      await FirestoreAdminUserRepository(db).setDisabled(uid: 'u1', disabled: true);
      final snap2 = await db.collection('users').doc('u2').get();
      expect(snap2.data()!['isDisabled'], isFalse);
    });
  });
}
