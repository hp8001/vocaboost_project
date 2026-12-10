import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/date_utils.dart';
import 'package:vocaboost_app/features/gamification/domain/reminder_coordinator.dart';
import 'package:vocaboost_app/features/gamification/domain/reminder_planner.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_reminder.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';
import '../../../helpers/pump_home.dart';

final _now = DateTime.utc(2026, 12, 10, 1, 0); // 08:00 giờ VN 10/12/2026

WordProgress _progress(String id, DateTime nextReview) => WordProgress(
      wordId: id,
      topicId: 'family',
      stability: 5,
      difficulty: 5,
      nextReviewDate: nextReview,
      totalReviews: 1,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

UserProfile _streakProfile({required DateTime lastStudyDate, int streak = 3}) =>
    makeHomeProfile(currentStreak: streak, lastStudyDate: lastStudyDate);

ReminderCoordinator _coordinator({
  required FakeReminderScheduler scheduler,
  required FakeProgressRepository progress,
  required FakeVocabularyRepository vocab,
  required FakeTopicRepository topics,
  required Future<UserProfile?> Function(String uid) loadProfile,
}) {
  return ReminderCoordinator(
    scheduler: scheduler,
    planner: const ReminderPlanner(),
    progressRepository: progress,
    vocabularyRepository: vocab,
    topicRepository: topics,
    now: () => _now,
    loadProfile: loadProfile,
  );
}

void main() {
  group('ReminderCoordinator.reschedule', () {
    test('công tắc tắt (remindersEnabled=false) → cancelAll và không schedule', () async {
      final scheduler = FakeReminderScheduler();
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: FakeProgressRepository(),
        vocab: FakeVocabularyRepository(),
        topics: FakeTopicRepository(),
        loadProfile: (_) async => _streakProfile(lastStudyDate: DateTime.utc(2026, 12, 9, 17, 0)),
      );

      await coordinator.reschedule(uid: 'u1', remindersEnabled: false);

      expect(scheduler.cancelAllCalls, 1);
      expect(scheduler.scheduled, isEmpty);
    });

    test('chưa có quyền → cancelAll và không schedule', () async {
      final scheduler = FakeReminderScheduler(permission: false);
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: FakeProgressRepository(),
        vocab: FakeVocabularyRepository(),
        topics: FakeTopicRepository(),
        loadProfile: (_) async => _streakProfile(lastStudyDate: DateTime.utc(2026, 12, 9, 17, 0)),
      );

      await coordinator.reschedule(uid: 'u1', remindersEnabled: true);

      expect(scheduler.cancelAllCalls, 1);
      expect(scheduler.scheduled, isEmpty);
    });

    test('có quyền → schedule đúng output planner (now/profile/progress giả)', () async {
      final progress = FakeProgressRepository(
        progressByWord: {'w1': _progress('w1', DateTime.utc(2026, 12, 5, 0, 0))},
      );
      final vocab = FakeVocabularyRepository(vocabularies: [makeVocabulary()]);
      final topics = FakeTopicRepository(topics: [makeTopic()]);
      final profile = _streakProfile(lastStudyDate: DateTime.utc(2026, 12, 8, 17, 0));
      final scheduler = FakeReminderScheduler();
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: progress,
        vocab: vocab,
        topics: topics,
        loadProfile: (_) async => profile,
      );

      await coordinator.reschedule(uid: 'u1', remindersEnabled: true);

      final expected = const ReminderPlanner().planReminders(
        now: _now,
        dueDates: [DateTime.utc(2026, 12, 5, 0, 0)],
        currentStreak: profile.currentStreak,
        lastStudyDate: profile.lastStudyDate,
      );
      expect(scheduler.scheduled, expected);
      expect(scheduler.scheduled, isNotEmpty);
    });

    test('cancelAll được gọi TRƯỚC schedule khi có quyền', () async {
      final scheduler = FakeReminderScheduler();
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: FakeProgressRepository(
          progressByWord: {'w1': _progress('w1', DateTime.utc(2026, 12, 5, 0, 0))},
        ),
        vocab: FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
        topics: FakeTopicRepository(topics: [makeTopic()]),
        loadProfile: (_) async => _streakProfile(lastStudyDate: DateTime.utc(2026, 12, 9, 17, 0)),
      );

      await coordinator.reschedule(uid: 'u1', remindersEnabled: true);

      expect(scheduler.callLog.where((e) => e == 'cancelAll' || e == 'schedule'),
          ['cancelAll', 'schedule']);
    });

    test('lỗi repo bị nuốt → không schedule, không ném', () async {
      final progress = FakeProgressRepository(errorToThrow: StateError('mất mạng'));
      final scheduler = FakeReminderScheduler();
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: progress,
        vocab: FakeVocabularyRepository(),
        topics: FakeTopicRepository(),
        loadProfile: (_) async => _streakProfile(lastStudyDate: DateTime.utc(2026, 12, 9, 17, 0)),
      );

      await coordinator.reschedule(uid: 'u1', remindersEnabled: true);

      expect(scheduler.scheduled, isEmpty);
      expect(scheduler.cancelAllCalls, 0);
    });

    test('lỗi scheduler.schedule bị nuốt → không ném', () async {
      final scheduler = FakeReminderScheduler()..scheduleErrorToThrow = Exception('boom');
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: FakeProgressRepository(
          progressByWord: {'w1': _progress('w1', DateTime.utc(2026, 12, 5, 0, 0))},
        ),
        vocab: FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
        topics: FakeTopicRepository(topics: [makeTopic()]),
        loadProfile: (_) async => _streakProfile(lastStudyDate: DateTime.utc(2026, 12, 9, 17, 0)),
      );

      await coordinator.reschedule(uid: 'u1', remindersEnabled: true);
    });

    test('lỗi scheduler.cancelAll (nhánh tắt) bị nuốt → không ném', () async {
      final scheduler = FakeReminderScheduler()..cancelAllErrorToThrow = Exception('boom');
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: FakeProgressRepository(),
        vocab: FakeVocabularyRepository(),
        topics: FakeTopicRepository(),
        loadProfile: (_) async => _streakProfile(lastStudyDate: DateTime.utc(2026, 12, 9, 17, 0)),
      );

      await coordinator.reschedule(uid: 'u1', remindersEnabled: false);
    });

    test('hai reschedule đồng thời chạy tuần tự (GỘP: lần sau chờ lần trước)', () async {
      final log = <String>[];
      final gate = Completer<UserProfile?>();
      Future<UserProfile?> loader(String uid) async {
        log.add('start');
        final p = await gate.future;
        log.add('end');
        return p;
      }

      final scheduler = FakeReminderScheduler();
      final progress = FakeProgressRepository(
        progressByWord: {'w1': _progress('w1', DateTime.utc(2026, 12, 5, 0, 0))},
      );
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: progress,
        vocab: FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
        topics: FakeTopicRepository(topics: [makeTopic()]),
        loadProfile: loader,
      );

      final f1 = coordinator.reschedule(uid: 'u1', remindersEnabled: true);
      final f2 = coordinator.reschedule(uid: 'u1', remindersEnabled: true);

      await Future<void>.delayed(Duration.zero);
      // Lần 2 chưa chạy khi lần 1 còn đang chạy.
      expect(log, ['start']);

      gate.complete(_streakProfile(lastStudyDate: DateTime.utc(2026, 12, 9, 17, 0)));
      await Future.wait([f1, f2]);

      expect(log, ['start', 'end', 'start', 'end']);
      expect(progress.fetchAllCalls, 2);
    });

    test('profile MỚI (đã học hôm nay) → KHÔNG sinh nhắc "chưa học" hôm nay', () async {
      final freshStart = startOfVietnamDayUtc(_now);
      final scheduler = FakeReminderScheduler();
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: FakeProgressRepository(
          progressByWord: {'w1': _progress('w1', DateTime.utc(2026, 12, 5, 0, 0))},
        ),
        vocab: FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
        topics: FakeTopicRepository(topics: [makeTopic()]),
        loadProfile: (_) async => _streakProfile(lastStudyDate: freshStart),
      );

      await coordinator.reschedule(uid: 'u1', remindersEnabled: true);

      final streakEntries =
          scheduler.scheduled.where((r) => r.kind == ReminderKind.streak).toList();
      expect(streakEntries, hasLength(1));
      expect(streakEntries.single.body, isNot(contains('chưa học')));
      // 20:00 ngày mai VN = 2026-12-11 13:00Z.
      expect(streakEntries.single.scheduledAt, DateTime.utc(2026, 12, 11, 13, 0));
    });

    test('profile CŨ (hôm qua) → vẫn nhắc "chưa học" hôm nay (chứng minh cần đọc mới)', () async {
      final yesterdayStart = startOfVietnamDayUtc(_now).subtract(const Duration(days: 1));
      final scheduler = FakeReminderScheduler();
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: FakeProgressRepository(
          progressByWord: {'w1': _progress('w1', DateTime.utc(2026, 12, 5, 0, 0))},
        ),
        vocab: FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
        topics: FakeTopicRepository(topics: [makeTopic()]),
        loadProfile: (_) async => _streakProfile(lastStudyDate: yesterdayStart),
      );

      await coordinator.reschedule(uid: 'u1', remindersEnabled: true);

      final streakEntries =
          scheduler.scheduled.where((r) => r.kind == ReminderKind.streak).toList();
      expect(streakEntries, hasLength(1));
      expect(streakEntries.single.body, contains('chưa học'));
      // 20:00 hôm nay VN = 2026-12-10 13:00Z.
      expect(streakEntries.single.scheduledAt, DateTime.utc(2026, 12, 10, 13, 0));
    });
  });

  group('ReminderCoordinator.showTestIn', () {
    test('chưa quyền → xin quyền; từ chối → noPermission, không showTestIn', () async {
      final scheduler = FakeReminderScheduler(permission: false);
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: FakeProgressRepository(),
        vocab: FakeVocabularyRepository(),
        topics: FakeTopicRepository(),
        loadProfile: (_) async => null,
      );

      final outcome = await coordinator.showTestIn(const Duration(seconds: 10));

      expect(outcome, ReminderTestOutcome.noPermission);
      expect(scheduler.requestPermissionCalled, isTrue);
      expect(scheduler.showTestInCalls, 0);
    });

    test('chưa quyền → xin quyền; đồng ý → scheduled + showTestIn(delay)', () async {
      final scheduler = FakeReminderScheduler(permission: false, grantOnRequest: true);
      final coordinator = _coordinator(
        scheduler: scheduler,
        progress: FakeProgressRepository(),
        vocab: FakeVocabularyRepository(),
        topics: FakeTopicRepository(),
        loadProfile: (_) async => null,
      );

      final outcome = await coordinator.showTestIn(const Duration(seconds: 10));

      expect(outcome, ReminderTestOutcome.scheduled);
      expect(scheduler.requestPermissionCalled, isTrue);
      expect(scheduler.showTestInCalls, 1);
      expect(scheduler.lastTestDelay, const Duration(seconds: 10));
    });
  });
}
