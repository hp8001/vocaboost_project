// ignore_for_file: prefer_initializing_formals
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;

import '../../learning/domain/progress_repository.dart';
import '../../profile/domain/user_profile.dart';
import '../../vocabulary/domain/topic_repository.dart';
import '../../vocabulary/domain/vocabulary_repository.dart';
import 'reminder_planner.dart';
import 'reminder_scheduler.dart';

/// Kết quả của [ReminderCoordinator.showTestIn].
enum ReminderTestOutcome { scheduled, noPermission }

/// Điều phối nhắc học ở mức ứng dụng (logic thuần, test được bằng fake).
///
/// `reschedule`:
/// - Công tắc tắt → hủy toàn bộ lịch (cancelAll) và không đặt gì.
/// - Chưa có quyền → hủy toàn bộ lịch và không đặt gì.
/// - Ngược lại: đọc progress + từ active + chủ đề active + hồ sơ (MỚI từ
///   Firestore, không cache) → `dueDatesOfActiveWords` + `ReminderPlanner` →
///   hủy lịch cũ rồi đặt lịch mới.
///
/// Mọi lỗi đều bị nuốt (best-effort). Các lần gọi `reschedule` đồng thời chạy
/// tuần tự (GỘP: lần sau chờ lần đang chạy xong mới chạy).
class ReminderCoordinator {
  ReminderCoordinator({
    required ReminderScheduler scheduler,
    required ReminderPlanner planner,
    required ProgressRepository progressRepository,
    required VocabularyRepository vocabularyRepository,
    required TopicRepository topicRepository,
    required DateTime Function() now,
    required Future<UserProfile?> Function(String uid) loadProfile,
  })  : _scheduler = scheduler,
        _planner = planner,
        _progressRepository = progressRepository,
        _vocabularyRepository = vocabularyRepository,
        _topicRepository = topicRepository,
        _now = now,
        _loadProfile = loadProfile;

  final ReminderScheduler _scheduler;
  final ReminderPlanner _planner;
  final ProgressRepository _progressRepository;
  final VocabularyRepository _vocabularyRepository;
  final TopicRepository _topicRepository;
  final DateTime Function() _now;
  final Future<UserProfile?> Function(String uid) _loadProfile;

  Future<void> _inFlight = Future.value();

  /// Nhiều yêu cầu đồng thời sẽ chạy tuần tự: khi một lần đang chạy, các yêu
  /// cầu dồn tới sẽ chờ lần đó xong rồi mới chạy tiếp (mỗi yêu cầu vẫn chỉ
  /// chạy đúng một lần).
  Future<void> reschedule({required String uid, required bool remindersEnabled}) {
    final run = _inFlight
        .then((_) => _rescheduleInner(uid: uid, remindersEnabled: remindersEnabled));
    _inFlight = run.catchError((Object _) {});
    return run;
  }

  Future<void> _rescheduleInner({
    required String uid,
    required bool remindersEnabled,
  }) async {
    try {
      if (!remindersEnabled) {
        await _scheduler.cancelAll();
        return;
      }
      if (!await _scheduler.hasPermission()) {
        await _scheduler.cancelAll();
        return;
      }

      final progress = await _progressRepository.fetchAll(uid: uid);
      final vocabs = await _vocabularyRepository.fetchAllActive();
      final topics = await _topicRepository.fetchActiveTopics();
      final profile = await _loadProfile(uid);

      final dueDates = dueDatesOfActiveWords(
        progress: progress,
        activeVocabs: vocabs,
        activeTopics: topics,
      );
      final planned = _planner.planReminders(
        now: _now(),
        dueDates: dueDates,
        currentStreak: profile?.currentStreak ?? 0,
        lastStudyDate: profile?.lastStudyDate,
      );

      await _scheduler.cancelAll();
      if (planned.isNotEmpty) await _scheduler.schedule(planned);
    } catch (e) {
      _log(e);
    }
  }

  Future<void> cancelAll() async {
    try {
      await _scheduler.cancelAll();
    } catch (e) {
      _log(e);
    }
  }

  /// Nút 'Gửi thông báo thử' (Hồ sơ): xin quyền nếu cần rồi đặt thông báo thử.
  Future<ReminderTestOutcome> showTestIn(Duration delay) async {
    try {
      if (!await _scheduler.hasPermission()) {
        final granted = await _scheduler.requestPermission();
        if (!granted && !await _scheduler.hasPermission()) {
          return ReminderTestOutcome.noPermission;
        }
      }
      await _scheduler.showTestIn(delay);
      return ReminderTestOutcome.scheduled;
    } catch (e) {
      _log(e);
      return ReminderTestOutcome.noPermission;
    }
  }

  void _log(Object e) {
    if (kDebugMode) debugPrint('[ReminderCoordinator] $e');
  }
}
