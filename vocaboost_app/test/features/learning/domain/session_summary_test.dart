import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/session_summary.dart';

SessionSummary makeSummary({
  Map<int, int> ratingCounts = const {1: 1, 3: 2},
}) =>
    SessionSummary(
      startedAt: DateTime.utc(2026, 11, 20, 8, 0),
      finishedAt: DateTime.utc(2026, 11, 20, 8, 5),
      wordsStudied: 3,
      correctCount: 2,
      incorrectCount: 1,
      ratingCounts: ratingCounts,
    );

void main() {
  group('SessionSummary', () {
    test('isCorrect: Again=false, Hard/Good/Easy=true', () {
      expect(SessionSummary.isCorrect(1), isFalse);
      expect(SessionSummary.isCorrect(2), isTrue);
      expect(SessionSummary.isCorrect(3), isTrue);
      expect(SessionSummary.isCorrect(4), isTrue);
    });

    test('ratingCounts được giữ bất biến (unmodifiable)', () {
      final summary = makeSummary();
      expect(summary.ratingCounts, {1: 1, 3: 2});
      expect(() => summary.ratingCounts[4] = 1, throwsUnsupportedError);
    });

    test('equality theo toàn bộ field (kể cả ratingCounts)', () {
      final a = makeSummary();
      final b = makeSummary();
      expect(a, b);
      expect(a.hashCode, b.hashCode);

      final c = makeSummary(ratingCounts: {1: 1, 3: 3});
      expect(a == c, isFalse);
    });
  });
}
