import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/date_utils.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/statistics/domain/study_session.dart';
import 'package:vocaboost_app/features/statistics/domain/words_per_day.dart';

StudySession _session({
  required DateTime date,
  String type = 'learn',
  int words = 5,
}) =>
    StudySession(
      date: date,
      wordsStudied: words,
      correctCount: words,
      incorrectCount: 0,
      xpEarned: words * 10,
      durationSeconds: words * 10,
      sessionType: type,
    );

void main() {
  group('WordsPerDay.perDay', () {
    test('trả đúng N ngày, cũ → mới, ngày trống = 0', () {
      final now = DateTime.utc(2026, 11, 28, 17, 0); // 00:00 VN 29/11
      final result = WordsPerDay.perDay(sessions: const [], now: now, days: 7);
      expect(result, hasLength(7));
      final today = startOfVietnamDayUtc(now);
      expect(result.last.day, today);
      expect(result.first.day, today.subtract(const Duration(days: 6)));
      for (var i = 1; i < result.length; i++) {
        expect(result[i].day.isAfter(result[i - 1].day), isTrue);
      }
      for (final d in result) {
        expect(d.learned, 0);
        expect(d.reviewed, 0);
      }
    });

    test('days = 30 → đúng 30 phần tử', () {
      final now = DateTime.utc(2026, 11, 28, 8, 0);
      final result = WordsPerDay.perDay(
        sessions: const [],
        now: now,
        days: 30,
      );
      expect(result, hasLength(30));
      expect(
        result.first.day,
        startOfVietnamDayUtc(now).subtract(const Duration(days: 29)),
      );
    });

    test('ranh giới UTC+7: 16:59Z và 17:00Z thuộc 2 ngày VN khác nhau', () {
      final now = DateTime.utc(2026, 11, 28, 17, 0);
      final result = WordsPerDay.perDay(
        sessions: [
          _session(
            date: DateTime.utc(2026, 11, 27, 16, 59),
            type: SessionType.learn.name,
          ),
          _session(
            date: DateTime.utc(2026, 11, 27, 17, 0),
            type: SessionType.review.name,
          ),
        ],
        now: now,
        days: 7,
      );
      final dayBefore =
          startOfVietnamDayUtc(DateTime.utc(2026, 11, 27, 16, 59));
      final dayAfter =
          startOfVietnamDayUtc(DateTime.utc(2026, 11, 27, 17, 0));
      expect(dayBefore, isNot(equals(dayAfter)));
      final bBefore = result.singleWhere((d) => d.day == dayBefore);
      final bAfter = result.singleWhere((d) => d.day == dayAfter);
      expect(bBefore.learned, 1);
      expect(bBefore.reviewed, 0);
      expect(bAfter.learned, 0);
      expect(bAfter.reviewed, 1);
    });

    test('phiên pronunciation bị bỏ qua', () {
      final now = DateTime.utc(2026, 11, 28, 8, 0);
      final result = WordsPerDay.perDay(
        sessions: [
          _session(
            date: DateTime.utc(2026, 11, 27, 8, 0),
            type: SessionType.pronunciation.name,
          ),
        ],
        now: now,
        days: 7,
      );
      for (final d in result) {
        expect(d.learned, 0);
        expect(d.reviewed, 0);
      }
    });

    test('phiên ngoài cửa sổ (cũ hơn windowStart) bị bỏ qua', () {
      final now = DateTime.utc(2026, 11, 28, 8, 0);
      final result = WordsPerDay.perDay(
        sessions: [
          _session(
            date: DateTime.utc(2026, 11, 20, 8, 0),
            type: SessionType.learn.name,
          ),
        ],
        now: now,
        days: 7,
      );
      for (final d in result) {
        expect(d.learned, 0);
      }
    });

    test('phiên trong tương lai (sau hôm nay) bị bỏ qua', () {
      final now = DateTime.utc(2026, 11, 28, 8, 0);
      final result = WordsPerDay.perDay(
        sessions: [
          _session(
            date: DateTime.utc(2026, 11, 29, 8, 0),
            type: SessionType.learn.name,
          ),
        ],
        now: now,
        days: 7,
      );
      for (final d in result) {
        expect(d.learned, 0);
      }
    });

    test('nhiều phiên cùng ngày gộp lại', () {
      final now = DateTime.utc(2026, 11, 28, 8, 0);
      final result = WordsPerDay.perDay(
        sessions: [
          _session(
            date: DateTime.utc(2026, 11, 27, 2, 0),
            type: SessionType.learn.name,
          ),
          _session(
            date: DateTime.utc(2026, 11, 27, 10, 0),
            type: SessionType.learn.name,
          ),
          _session(
            date: DateTime.utc(2026, 11, 27, 16, 0), // 23:00 VN 27/11
            type: SessionType.review.name,
          ),
        ],
        now: now,
        days: 7,
      );
      final day = startOfVietnamDayUtc(DateTime.utc(2026, 11, 27, 8, 0));
      final bucket = result.singleWhere((d) => d.day == day);
      expect(bucket.learned, 2);
      expect(bucket.reviewed, 1);
    });

    test('sessionType lạ bị bỏ qua, không crash, không tính', () {
      final now = DateTime.utc(2026, 11, 28, 8, 0);
      final result = WordsPerDay.perDay(
        sessions: [
          _session(
            date: DateTime.utc(2026, 11, 27, 8, 0),
            type: 'typo',
          ),
        ],
        now: now,
        days: 7,
      );
      for (final d in result) {
        expect(d.learned, 0);
        expect(d.reviewed, 0);
      }
    });

    test('quiz (ghi là review) tính vào chuỗi review', () {
      final now = DateTime.utc(2026, 11, 28, 8, 0);
      final result = WordsPerDay.perDay(
        sessions: [
          _session(
            date: DateTime.utc(2026, 11, 27, 8, 0),
            type: SessionType.quiz.name,
          ),
          _session(
            date: DateTime.utc(2026, 11, 27, 9, 0),
            type: SessionType.review.name,
          ),
        ],
        now: now,
        days: 7,
      );
      final day = startOfVietnamDayUtc(DateTime.utc(2026, 11, 27, 8, 0));
      final bucket = result.singleWhere((d) => d.day == day);
      expect(bucket.learned, 0);
      expect(bucket.reviewed, 2);
    });

    test('days <= 0 trả danh sách rỗng', () {
      final now = DateTime.utc(2026, 11, 28, 8, 0);
      expect(
        WordsPerDay.perDay(sessions: const [], now: now, days: 0),
        isEmpty,
      );
      expect(
        WordsPerDay.perDay(sessions: const [], now: now, days: -3),
        isEmpty,
      );
    });

    test('trộn learn/review/phát âm → chỉ đếm learn/review', () {
      final now = DateTime.utc(2026, 11, 28, 8, 0);
      final result = WordsPerDay.perDay(
        sessions: [
          _session(
            date: DateTime.utc(2026, 11, 27, 8, 0),
            type: SessionType.learn.name,
            words: 10,
          ),
          _session(
            date: DateTime.utc(2026, 11, 27, 9, 0),
            type: SessionType.review.name,
            words: 4,
          ),
          _session(
            date: DateTime.utc(2026, 11, 27, 10, 0),
            type: SessionType.pronunciation.name,
            words: 6,
          ),
        ],
        now: now,
        days: 7,
      );
      final day = startOfVietnamDayUtc(DateTime.utc(2026, 11, 27, 8, 0));
      final bucket = result.singleWhere((d) => d.day == day);
      expect(bucket.learned, 1);
      expect(bucket.reviewed, 1);
    });
  });
}
