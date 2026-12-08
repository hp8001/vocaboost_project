import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/gamification/domain/session_record_builder.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';

void main() {
  const builder = SessionRecordBuilder();

  SessionSummary summary({
    SessionType sessionType = SessionType.learn,
    DateTime? startedAt,
    DateTime? finishedAt,
    int wordsStudied = 10,
    int correctCount = 10,
    int incorrectCount = 0,
    int dueCorrectCount = 0,
    Map<int, int> ratingCounts = const {},
    int pronunciationXp = 0,
  }) =>
      SessionSummary(
        startedAt: startedAt ?? DateTime.utc(2026, 11, 27, 8),
        finishedAt: finishedAt ?? DateTime.utc(2026, 11, 27, 8, 5),
        wordsStudied: wordsStudied,
        correctCount: correctCount,
        incorrectCount: incorrectCount,
        dueCorrectCount: dueCorrectCount,
        ratingCounts: ratingCounts,
        sessionType: sessionType,
        pronunciationXp: pronunciationXp,
      );

  const expectedKeys = {
    'date',
    'wordsStudied',
    'correctCount',
    'incorrectCount',
    'xpEarned',
    'durationSeconds',
    'sessionType',
  };

  group('SessionRecordBuilder', () {
    test('quiz → sessionType "review"', () {
      final record = builder.build(summary(sessionType: SessionType.quiz))!;
      expect(record.sessionType, 'review');
    });

    test('learn/review giữ nguyên tên', () {
      expect(builder.build(summary())!.sessionType, 'learn');
      expect(
        builder.build(summary(sessionType: SessionType.review))!.sessionType,
        'review',
      );
    });

    test('date = finishedAt (UTC)', () {
      final finishedAt = DateTime.utc(2026, 11, 27, 8, 5);
      final record = builder.build(summary(finishedAt: finishedAt))!;
      expect(record.date, finishedAt);
      expect(record.date.isUtc, isTrue);
    });

    test('durationSeconds = finishedAt − startedAt', () {
      final record = builder.build(summary(
        startedAt: DateTime.utc(2026, 11, 27, 8),
        finishedAt: DateTime.utc(2026, 11, 27, 8, 5),
      ))!;
      expect(record.durationSeconds, 300);
    });

    test('durationSeconds kẹp dưới = wordsStudied (0 giây / âm)', () {
      final zero = builder.build(summary(
        startedAt: DateTime.utc(2026, 11, 27, 8),
        finishedAt: DateTime.utc(2026, 11, 27, 8),
      ))!;
      expect(zero.durationSeconds, 10);

      final negative = builder.build(summary(
        startedAt: DateTime.utc(2026, 11, 27, 8, 5),
        finishedAt: DateTime.utc(2026, 11, 27, 8),
      ))!;
      expect(negative.durationSeconds, 10);
    });

    test('durationSeconds kẹp trên = 21600 (7 giờ)', () {
      final record = builder.build(summary(
        startedAt: DateTime.utc(2026, 11, 27, 0),
        finishedAt: DateTime.utc(2026, 11, 27, 8),
      ))!;
      expect(record.durationSeconds, 21600);
    });

    test('đúng 7 khóa và xpEarned không chứa thưởng', () {
      final record = builder.build(summary(wordsStudied: 10))!;
      expect(record.toMap().keys.toSet(), expectedKeys);
      expect(record.xpEarned, 100); // 10 × learnNewWordXp, không có thưởng
    });

    test('wordsStudied < 1 → null', () {
      expect(builder.build(summary(wordsStudied: 0)), isNull);
      expect(builder.build(summary(wordsStudied: -1)), isNull);
    });

    test('mô phỏng điều kiện số học của rules', () {
      final now = DateTime.utc(2026, 11, 27, 12, 0);
      final record = builder.build(summary(
        startedAt: now.subtract(const Duration(minutes: 30)),
        finishedAt: now,
        wordsStudied: 10,
        correctCount: 8,
        incorrectCount: 2,
        ratingCounts: const {1: 2, 3: 6, 4: 2},
      ))!;

      expect(record.toMap().keys.toSet(), expectedKeys);
      expect(record.wordsStudied, inInclusiveRange(1, 100));
      expect(record.correctCount, inInclusiveRange(0, 200));
      expect(record.incorrectCount, inInclusiveRange(0, 200));
      expect(record.xpEarned, isA<int>());
      expect(
        record.xpEarned,
        inInclusiveRange(0, record.wordsStudied * 15),
      );
      expect(
        record.durationSeconds,
        inInclusiveRange(record.wordsStudied, 21600),
      );
      expect(
        record.date.isBefore(now.add(const Duration(minutes: 5))),
        isTrue,
      );
      expect(['learn', 'review', 'pronunciation'], contains(record.sessionType));
    });

    test('pronunciation → sessionType "pronunciation", xpEarned giữ pronunciationXp', () {
      final record = builder.build(summary(
        sessionType: SessionType.pronunciation,
        wordsStudied: 3,
        correctCount: 2,
        incorrectCount: 1,
        pronunciationXp: 22,
      ))!;
      expect(record.sessionType, 'pronunciation');
      expect(record.xpEarned, 22);
      expect(record.xpEarned, lessThanOrEqualTo(3 * 15));
    });

    test('pronunciation với pronunciationXp vượt trần bị kẹp ≤ words×15', () {
      final record = builder.build(summary(
        sessionType: SessionType.pronunciation,
        wordsStudied: 2,
        pronunciationXp: 999,
      ))!;
      expect(record.xpEarned, 30);
    });
  });
}
