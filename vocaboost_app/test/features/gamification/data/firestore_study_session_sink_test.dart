import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/date_utils.dart';
import 'package:vocaboost_app/features/gamification/data/firestore_badge_master_repository.dart';
import 'package:vocaboost_app/features/gamification/data/firestore_study_session_sink.dart';
import 'package:vocaboost_app/features/gamification/data/firestore_today_learned_reader.dart';
import 'package:vocaboost_app/features/gamification/data/firestore_user_badge_repository.dart';
import 'package:vocaboost_app/features/gamification/domain/badge_definition.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';

// 09:00 VN ngày 28/11/2026 → đầu ngày UTC+7 = 2026-11-27 17:00Z.
final fixedNow = DateTime.utc(2026, 11, 28, 2, 0, 0);
final startToday = startOfVietnamDayUtc(fixedNow);

class _ThrowingBadgeMasterRepository implements BadgeMasterRepository {
  @override
  Future<List<BadgeDefinition>> fetchAll() async =>
      throw Exception('badges_master offline');
}

class _ThrowingUserBadgeRepository implements UserBadgeRepository {
  @override
  Future<Set<String>> fetchOwnedIds(String uid) async =>
      throw Exception('owned badges offline');
}

class _ThrowingTodayLearnedReader implements TodayLearnedReader {
  @override
  Future<int> learnedToday({required String uid, required DateTime now}) async =>
      throw Exception('sessions query offline');
}

Future<void> seedUser(FakeFirebaseFirestore db, {String uid = 'u1'}) async {
  await db.collection('users').doc(uid).set({
    'uid': uid,
    'displayName': 'Hòa',
    'email': 'hoa@example.com',
    'photoUrl': null,
    'role': 'learner',
    'level': 1,
    'totalXP': 0,
    'currentStreak': 0,
    'longestStreak': 0,
    'lastStudyDate': null,
    'weeklyXP': 0,
    'weeklyXPResetAt': DateTime.utc(2026, 12, 1, 17, 0, 0),
    'totalWordsLearned': 0,
    'dailyGoal': 10,
    'isDisabled': false,
    'createdAt': DateTime.utc(2026, 11, 1),
  });
}

Future<void> seedBadges(FakeFirebaseFirestore db) async {
  await db.collection('badges_master').doc('first_word').set({
    'id': 'first_word',
    'nameVi': 'Bước đầu tiên',
    'icon': '🎯',
    'description': 'Học từ đầu tiên',
    'conditionType': 'words_learned',
    'conditionValue': 1,
  });
  await db.collection('badges_master').doc('words_10').set({
    'id': 'words_10',
    'nameVi': 'Người mới bắt đầu',
    'icon': '📖',
    'description': 'Học 10 từ',
    'conditionType': 'words_learned',
    'conditionValue': 10,
  });
}

FirestoreStudySessionSink makeSink(
  FakeFirebaseFirestore db, {
  String? uid = 'u1',
  BadgeMasterRepository? badgeMasterRepository,
  UserBadgeRepository? userBadgeRepository,
  TodayLearnedReader? todayLearnedReader,
}) {
  return FirestoreStudySessionSink(
    firestore: db,
    currentUid: () => uid,
    now: () => fixedNow,
    badgeMasterRepository: badgeMasterRepository,
    userBadgeRepository: userBadgeRepository,
    todayLearnedReader: todayLearnedReader,
  );
}

SessionSummary learnSummary({int wordsStudied = 10}) => SessionSummary(
      startedAt: DateTime.utc(2026, 11, 28, 1, 55),
      finishedAt: DateTime.utc(2026, 11, 28, 2, 0, 0),
      wordsStudied: wordsStudied,
      correctCount: wordsStudied,
      incorrectCount: 0,
      ratingCounts: const {},
      topicId: 'family',
      topicCompleted: false,
    );

SessionSummary quizSummary() => SessionSummary(
      startedAt: DateTime.utc(2026, 11, 28, 1, 55),
      finishedAt: DateTime.utc(2026, 11, 28, 2, 0, 0),
      wordsStudied: 10,
      correctCount: 4,
      incorrectCount: 2,
      dueCorrectCount: 4,
      ratingCounts: const {},
      sessionType: SessionType.quiz,
    );

Map<String, dynamic> norm(Map<String, dynamic> data) {
  return {
    for (final entry in data.entries)
      entry.key: entry.value is Timestamp
          ? (entry.value as Timestamp).toDate().toUtc()
          : entry.value,
  };
}

Future<Map<String, dynamic>> userDoc(
  FakeFirebaseFirestore db,
  String uid,
) async {
  final snap = await db.collection('users').doc(uid).get();
  return snap.data()!;
}

Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> sessionsOf(
  FakeFirebaseFirestore db,
  String uid,
) async {
  final snap = await db
      .collection('users')
      .doc(uid)
      .collection('sessions')
      .get();
  return snap.docs;
}

Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> badgesOf(
  FakeFirebaseFirestore db,
  String uid,
) async {
  final snap = await db
      .collection('users')
      .doc(uid)
      .collection('badges')
      .get();
  return snap.docs;
}

void main() {
  group('FirestoreStudySessionSink', () {
    test(
        'phiên learn 10 từ: ghi đúng 1 session (7 khóa) + cập nhật users + '
        'trao huy hiệu mới', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);

      await makeSink(db).accept(learnSummary());

      final sessions = await sessionsOf(db, 'u1');
      expect(sessions, hasLength(1));
      final s = sessions.single.data();
      expect(s.keys.toSet(), {
        'date',
        'wordsStudied',
        'correctCount',
        'incorrectCount',
        'xpEarned',
        'durationSeconds',
        'sessionType',
      });
      expect(norm(s)['date'], fixedNow); // finishedAt UTC
      expect(s['wordsStudied'], 10);
      expect(s['correctCount'], 10);
      expect(s['incorrectCount'], 0);
      expect(s['xpEarned'], 100);
      expect(s['durationSeconds'], 300);

      final u = norm(await userDoc(db, 'u1'));
      expect(u['totalXP'], 120); // 100 từ vựng + 20 mục tiêu ngày
      expect(u['level'], 2);
      expect(u['currentStreak'], 1);
      expect(u['longestStreak'], 1);
      expect(u['lastStudyDate'], startToday);
      expect(u['totalWordsLearned'], 10);
      // Các field cấm không đổi.
      expect(u['weeklyXP'], 0);
      expect(u['weeklyXPResetAt'], DateTime.utc(2026, 12, 1, 17, 0, 0));
      expect(u['role'], 'learner');
      expect(u['isDisabled'], false);

      final badges = await badgesOf(db, 'u1');
      expect(badges.map((b) => b.id).toSet(), {'first_word', 'words_10'});
      for (final badge in badges) {
        final data = norm(badge.data());
        expect(data['badgeId'], badge.id);
        expect(data['earnedAt'], fixedNow);
        expect(data['notified'], false);
      }
    });

    test('mô phỏng điều kiện số học của rules cho doc sessions đã ghi', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      await makeSink(db).accept(learnSummary());

      final s = (await sessionsOf(db, 'u1')).single.data();
      final date = norm(s)['date'] as DateTime;
      expect(s['wordsStudied'], inInclusiveRange(1, 100));
      expect(s['correctCount'], inInclusiveRange(0, 200));
      expect(s['incorrectCount'], inInclusiveRange(0, 200));
      expect(s['xpEarned'], greaterThanOrEqualTo(0));
      expect(s['xpEarned'], lessThanOrEqualTo(s['wordsStudied'] * 15));
      expect(s['durationSeconds'], greaterThanOrEqualTo(s['wordsStudied']));
      expect(s['durationSeconds'], lessThanOrEqualTo(21600));
      // DateTime không hỗ trợ toán tử so sánh → dùng compareTo.
      expect(date.compareTo(fixedNow.add(const Duration(minutes: 5))) <= 0,
          isTrue);
      expect(s['sessionType'], isIn(['learn', 'review', 'pronunciation']));
    });

    test('quiz → sessionType review; totalWordsLearned không đổi', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      await makeSink(db).accept(quizSummary());

      final sessions = await sessionsOf(db, 'u1');
      expect(sessions, hasLength(1));
      expect(sessions.single.data()['sessionType'], 'review');

      final u = norm(await userDoc(db, 'u1'));
      expect(u['totalWordsLearned'], 0);
      expect(u['totalXP'], 22); // 4×5 + 2×1, không thưởng ngày
    });

    test('mục tiêu ngày UTC+7: 16:59:59Z hôm trước KHÔNG tính', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      await db.collection('users').doc('u1').collection('sessions').add({
        'date': DateTime.utc(2026, 11, 27, 16, 59, 59),
        'wordsStudied': 10,
        'correctCount': 10,
        'incorrectCount': 0,
        'xpEarned': 100,
        'durationSeconds': 300,
        'sessionType': 'learn',
      });

      await makeSink(db).accept(learnSummary());

      final u = norm(await userDoc(db, 'u1'));
      // learnedTodayBefore = 0 → vẫn được thưởng +20.
      expect(u['totalXP'], 120);
    });

    test('mục tiêu ngày UTC+7: 17:00:00Z ĐƯỢC tính → không thưởng thêm',
        () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      await db.collection('users').doc('u1').collection('sessions').add({
        'date': DateTime.utc(2026, 11, 27, 17, 0, 0),
        'wordsStudied': 10,
        'correctCount': 10,
        'incorrectCount': 0,
        'xpEarned': 100,
        'durationSeconds': 300,
        'sessionType': 'learn',
      });

      await makeSink(db).accept(learnSummary());

      final u = norm(await userDoc(db, 'u1'));
      // learnedTodayBefore = 10 → đã đạt mục tiêu → không +20.
      // (Phiên seed thêm trực tiếp nên không làm tăng totalWordsLearned.)
      expect(u['totalXP'], 100);
      expect(u['totalWordsLearned'], 10);
    });

    test('phiên learn thứ hai cùng ngày không thưởng mục tiêu ngày lần nữa',
        () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      final sink = makeSink(db);
      await sink.accept(learnSummary());
      await sink.accept(learnSummary());

      final u = norm(await userDoc(db, 'u1'));
      expect(u['totalXP'], 220); // 120 + 100 (không +20 lần hai)
      expect(u['totalWordsLearned'], 20);
      expect(u['level'], 2);
      expect(u['currentStreak'], 1);
    });

    test('chạy lại không trao trùng huy hiệu', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      final sink = makeSink(db);
      await sink.accept(learnSummary());
      await sink.accept(learnSummary());

      final badges = await badgesOf(db, 'u1');
      expect(badges, hasLength(2));
      expect(badges.map((b) => b.id).toSet(), {'first_word', 'words_10'});
    });

    test('đọc badges_master lỗi → phiên + XP vẫn ghi, không có huy hiệu',
        () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      final sink = makeSink(
        db,
        badgeMasterRepository: _ThrowingBadgeMasterRepository(),
      );
      await sink.accept(learnSummary());

      expect(await sessionsOf(db, 'u1'), hasLength(1));
      expect(norm(await userDoc(db, 'u1'))['totalXP'], 120);
      expect(await badgesOf(db, 'u1'), isEmpty);
    });

    test('đọc huy hiệu đã có lỗi → phiên + XP vẫn ghi, không có huy hiệu',
        () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      final sink = makeSink(
        db,
        userBadgeRepository: _ThrowingUserBadgeRepository(),
      );
      await sink.accept(learnSummary());

      expect(await sessionsOf(db, 'u1'), hasLength(1));
      expect(norm(await userDoc(db, 'u1'))['totalXP'], 120);
      expect(await badgesOf(db, 'u1'), isEmpty);
    });

    test('truy vấn mục tiêu ngày lỗi → vẫn ghi, không thưởng ngày', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      final sink = makeSink(
        db,
        todayLearnedReader: _ThrowingTodayLearnedReader(),
      );
      await sink.accept(learnSummary());

      expect(await sessionsOf(db, 'u1'), hasLength(1));
      final u = norm(await userDoc(db, 'u1'));
      expect(u['totalXP'], 100); // không +20
      final badges = await badgesOf(db, 'u1');
      expect(badges.map((b) => b.id).toSet(), {'first_word', 'words_10'});
    });

    test('không uid → không ghi gì', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      final sink = makeSink(db, uid: null);
      await sink.accept(learnSummary());

      expect(await sessionsOf(db, 'u1'), isEmpty);
      expect(norm(await userDoc(db, 'u1'))['totalXP'], 0);
      expect(await badgesOf(db, 'u1'), isEmpty);
    });

    test('không có hồ sơ → không ghi gì', () async {
      final db = FakeFirebaseFirestore();
      await seedBadges(db);
      await makeSink(db).accept(learnSummary());

      expect(await sessionsOf(db, 'u1'), isEmpty);
      final snap = await db.collection('users').doc('u1').get();
      expect(snap.exists, isFalse);
    });

    test('wordsStudied < 1 → không ghi gì', () async {
      final db = FakeFirebaseFirestore();
      await seedUser(db);
      await seedBadges(db);
      await makeSink(db).accept(learnSummary(wordsStudied: 0));

      expect(await sessionsOf(db, 'u1'), isEmpty);
      expect(norm(await userDoc(db, 'u1'))['totalXP'], 0);
      expect(await badgesOf(db, 'u1'), isEmpty);
    });
  });
}
