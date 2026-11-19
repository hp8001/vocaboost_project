import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/auth/data/firestore_profile_source.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile_snapshot.dart';

const _uid = 'u1';

Map<String, dynamic> _profileMap({int totalXP = 0}) {
  final now = DateTime.now().toUtc();
  return {
    'uid': _uid,
    'displayName': 'Minh',
    'email': 'minh@example.com',
    'photoUrl': null,
    'role': 'learner',
    'level': 1,
    'totalXP': totalXP,
    'currentStreak': 0,
    'longestStreak': 0,
    'lastStudyDate': null,
    'weeklyXP': 0,
    'weeklyXPResetAt': Timestamp.fromDate(now),
    'totalWordsLearned': 0,
    'dailyGoal': 10,
    'isDisabled': false,
    'createdAt': Timestamp.fromDate(now),
  };
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  group('FirestoreProfileSource', () {
    test('fetchProfile trả null khi doc chưa tồn tại', () async {
      final source = FirestoreProfileSource(FakeFirebaseFirestore());
      expect(await source.fetchProfile('missing'), isNull);
    });

    test('fetchProfile trả hồ sơ và chuyển Timestamp -> UTC đúng', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc(_uid).set(_profileMap());

      final source = FirestoreProfileSource(db);
      final profile = await source.fetchProfile(_uid);

      expect(profile, isNotNull);
      expect(profile!.uid, _uid);
      expect(profile.role, 'learner');
      expect(profile.createdAt.isUtc, isTrue);
      expect(profile.weeklyXPResetAt.isUtc, isTrue);
    });

    test('observeProfile: doc chưa có -> null; tạo doc -> phát hồ sơ', () async {
      final db = FakeFirebaseFirestore();
      final source = FirestoreProfileSource(db);

      final snapshots = <UserProfileSnapshot>[];
      final sub = source.observeProfile(_uid).listen(snapshots.add);
      await _flush();
      expect(snapshots.single.profile, isNull);
      expect(snapshots.single.fromCache, isFalse);

      await db.collection('users').doc(_uid).set(_profileMap());
      await _flush();
      expect(snapshots.last.profile, isNotNull);
      expect(snapshots.last.profile!.uid, _uid);
      expect(snapshots.last.fromCache, isFalse);

      await sub.cancel();
    });

    test('observeProfile: cập nhật doc -> phát hồ sơ mới', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc(_uid).set(_profileMap(totalXP: 10));
      final source = FirestoreProfileSource(db);

      final profiles = <UserProfile?>[];
      final sub = source.observeProfile(_uid).listen((s) => profiles.add(s.profile));
      await _flush();
      expect(profiles.last!.totalXP, 10);

      await db.collection('users').doc(_uid).update({'totalXP': 50});
      await _flush();
      expect(profiles.last!.totalXP, 50);

      await sub.cancel();
    });

    test('observeProfile qua FakeFirebaseFirestore luôn có fromCache == false', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc(_uid).set(_profileMap());
      final source = FirestoreProfileSource(db);

      final snapshots = <UserProfileSnapshot>[];
      final sub = source.observeProfile(_uid).listen(snapshots.add);
      await _flush();
      expect(snapshots.single.profile, isNotNull);
      expect(snapshots.single.fromCache, isFalse);

      await sub.cancel();
    });

    test('ensureProfileCreated tạo hồ sơ mặc định khi chưa có', () async {
      final db = FakeFirebaseFirestore();
      final source = FirestoreProfileSource(db);

      await source.ensureProfileCreated(
        uid: _uid,
        email: 'minh@example.com',
        displayName: 'Minh',
      );

      final profile = await source.fetchProfile(_uid);
      expect(profile, isNotNull);
      expect(profile!.role, 'learner');
      expect(profile.displayName, 'Minh');
      expect(profile.email, 'minh@example.com');
      expect(profile.isDisabled, isFalse);
    });

    test('ensureProfileCreated không ghi đè khi doc đã tồn tại', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc(_uid).set(_profileMap());
      final source = FirestoreProfileSource(db);

      await source.ensureProfileCreated(
        uid: _uid,
        email: 'khac@example.com',
        displayName: 'Khác',
      );

      final profile = await source.fetchProfile(_uid);
      expect(profile!.displayName, 'Minh');
      expect(profile.email, 'minh@example.com');
    });
  });
}
