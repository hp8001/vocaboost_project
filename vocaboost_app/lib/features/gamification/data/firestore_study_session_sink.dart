import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;

import '../../learning/domain/session_summary.dart';
import '../../learning/domain/study_session_sink.dart';
import '../../profile/domain/user_profile.dart';
import '../domain/badge_definition.dart';
import '../domain/session_record_builder.dart';
import '../domain/session_reward_calculator.dart';
import '../domain/user_badge.dart';
import 'firestore_badge_master_repository.dart';
import 'firestore_today_learned_reader.dart';
import 'firestore_user_badge_repository.dart';

/// Writer thật ghi kết quả một phiên học lên Firestore bằng **MỘT WriteBatch**:
///
/// 1. `users/{uid}/sessions/{sessionId}` — tạo mới (7 trường, date = UTC).
/// 2. Cập nhật `users/{uid}`: `totalXP`, `totalWordsLearned` (chỉ khi delta
///    > 0) dùng `FieldValue.increment`; `level`, `currentStreak`,
///    `longestStreak`, `lastStudyDate` = giá trị mới từ `SessionRewardCalculator`.
///    TUYỆT ĐỐI không đưa `role`/`isDisabled`/`weeklyXP`/`weeklyXPResetAt`
///    (firestore.rules sẽ từ chối cả batch).
/// 3. Trao huy hiệu mới vào `users/{uid}/badges/{badgeId}` (set, id doc =
///    badgeId, `earnedAt` = now UTC, `notified` = false).
///
/// Phụ thuộc vào closure/interface nhỏ để test được bằng
/// `fake_cloud_firestore`: Firestore, uid hiện tại (đọc **tại thời điểm
/// accept**), đồng hồ `now`, và 3 repository nhỏ (badges_master, badges đã có,
/// đọc mục tiêu ngày).
class FirestoreStudySessionSink implements StudySessionSink {
  FirestoreStudySessionSink({
    required this.firestore,
    required this.currentUid,
    required this.now,
    BadgeMasterRepository? badgeMasterRepository,
    UserBadgeRepository? userBadgeRepository,
    TodayLearnedReader? todayLearnedReader,
  })  : _badgeMasterRepository =
            badgeMasterRepository ?? FirestoreBadgeMasterRepository(firestore),
        _userBadgeRepository =
            userBadgeRepository ?? FirestoreUserBadgeRepository(firestore),
        _todayLearnedReader =
            todayLearnedReader ?? FirestoreTodayLearnedReader(firestore);

  final FirebaseFirestore firestore;

  /// Đọc uid tại thời điểm accept (không chụp lúc khởi tạo).
  final String? Function() currentUid;

  /// Đồng hồ inject được (mặc định `DateTime.now`).
  final DateTime Function() now;
  final BadgeMasterRepository _badgeMasterRepository;
  final UserBadgeRepository _userBadgeRepository;
  final TodayLearnedReader _todayLearnedReader;

  @override
  Future<void> accept(SessionSummary summary) async {
    final uid = currentUid();
    if (uid == null) {
      _log('Bỏ qua: chưa đăng nhập (uid = null).');
      return;
    }

    // Đọc hồ sơ TRƯợC khi commit batch (ưu tiên cache, lỗi → server).
    final profile = await _readProfile(uid);
    if (profile == null) {
      _log('Bỏ qua: không đọc được hồ sơ users/$uid.');
      return;
    }

    final record = const SessionRecordBuilder().build(summary);
    if (record == null) {
      _log('Bỏ qua: wordsStudied < 1 ($uid).');
      return;
    }

    // Mục tiêu ngày: chỉ phiên learn truy vấn; lỗi → bỏ thưởng ngày.
    var learnedTodayBefore = 0;
    if (summary.sessionType == SessionType.learn) {
      try {
        learnedTodayBefore = await _todayLearnedReader.learnedToday(
          uid: uid,
          now: now(),
        );
      } catch (e) {
        _log('Đọc mục tiêu ngày thất bại ($uid): $e — bỏ thưởng ngày.');
        learnedTodayBefore = profile.dailyGoal;
      }
    }

    // Huy hiệu: một trong hai lần đọc lỗi → bỏ phần huy hiệu.
    List<BadgeDefinition> badgeMaster = const [];
    Set<String> ownedBadgeIds = const {};
    var badgesOk = true;
    try {
      badgeMaster = await _badgeMasterRepository.fetchAll();
    } catch (e) {
      badgesOk = false;
      _log('Đọc badges_master thất bại ($uid): $e — bỏ phần huy hiệu.');
    }
    if (badgesOk) {
      try {
        ownedBadgeIds = await _userBadgeRepository.fetchOwnedIds(uid);
      } catch (e) {
        badgesOk = false;
        _log('Đọc huy hiệu đã có thất bại ($uid): $e — bỏ phần huy hiệu.');
      }
    }

    final result = const SessionRewardCalculator().calculate(
      summary: summary,
      stats: GamificationStats(
        totalXP: profile.totalXP,
        currentStreak: profile.currentStreak,
        longestStreak: profile.longestStreak,
        lastStudyDate: profile.lastStudyDate,
        totalWordsLearned: profile.totalWordsLearned,
        dailyGoal: profile.dailyGoal,
      ),
      learnedTodayBefore: learnedTodayBefore,
      badgeMaster: badgeMaster,
      ownedBadgeIds: ownedBadgeIds,
    );

    final batch = firestore.batch();

    // (i) Phiên học mới (chỉ create).
    final sessionRef = firestore
        .collection('users')
        .doc(uid)
        .collection('sessions')
        .doc();
    batch.set(sessionRef, record.toMap());

    // (ii) Cập nhật users — tuyệt đối không đưa role/isDisabled/weeklyXP/
    // weeklyXPResetAt (rules sẽ từ chối cả batch).
    final userRef = firestore.collection('users').doc(uid);
    final userUpdate = <String, dynamic>{
      'totalXP': FieldValue.increment(result.totalXpGain),
      'level': result.newLevel,
      'currentStreak': result.newStreak,
      'longestStreak': result.newLongestStreak,
      'lastStudyDate': result.newLastStudyDate,
    };
    if (result.wordsLearnedDelta > 0) {
      userUpdate['totalWordsLearned'] =
          FieldValue.increment(result.wordsLearnedDelta);
    }
    batch.update(userRef, userUpdate);

    // (iii) Trao huy hiệu mới.
    if (badgesOk) {
      final earnedAt = now().toUtc();
      for (final badge in result.newBadges) {
        final badgeRef = userRef.collection('badges').doc(badge.id);
        batch.set(
          badgeRef,
          UserBadge(
            badgeId: badge.id,
            earnedAt: earnedAt,
            notified: false,
          ).toMap(),
        );
      }
    }

    try {
      await batch.commit();
    } catch (e) {
      _log('Ghi WriteBatch thất bại ($uid): $e');
      rethrow;
    }
  }

  /// Đọc hồ sơ `users/{uid}`: ưu tiên `get` với `Source.cache` (đọc được cả
  /// ghi chưa đồng bộ); lỗi/không có → `get` mặc định (server).
  Future<UserProfile?> _readProfile(String uid) async {
    final ref = firestore.collection('users').doc(uid);
    DocumentSnapshot<Map<String, dynamic>>? snapshot;
    try {
      snapshot = await ref.get(const GetOptions(source: Source.cache));
    } catch (_) {
      snapshot = await _getDefault(ref);
    }
    if (snapshot == null) return null;

    if (!snapshot.exists || snapshot.data() == null) {
      if (snapshot.metadata.isFromCache) {
        // Không có cache → thử server một lần nữa.
        snapshot = await _getDefault(ref);
        if (snapshot == null) return null;
        if (!snapshot.exists || snapshot.data() == null) return null;
      } else {
        return null;
      }
    }

    final converted = <String, dynamic>{};
    final raw = snapshot.data()!;
    for (final entry in raw.entries) {
      converted[entry.key] = entry.value is Timestamp
          ? (entry.value as Timestamp).toDate()
          : entry.value;
    }
    try {
      return UserProfile.fromMap(converted);
    } catch (e) {
      _log('Phân tích hồ sơ users/$uid thất bại: $e');
      return null;
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _getDefault(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await ref.get();
    } catch (e) {
      _log('Đọc hồ sơ users/${ref.id} thất bại: $e');
      return null;
    }
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('[FirestoreStudySessionSink] $message');
  }
}
