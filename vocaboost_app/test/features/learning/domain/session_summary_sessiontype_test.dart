import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/session_summary.dart';

SessionSummary makeSummary({SessionType sessionType = SessionType.learn}) =>
    SessionSummary(
      startedAt: DateTime.utc(2026, 11, 20, 8, 0),
      finishedAt: DateTime.utc(2026, 11, 20, 8, 5),
      wordsStudied: 3,
      correctCount: 2,
      incorrectCount: 1,
      ratingCounts: const {2: 1, 3: 2},
      sessionType: sessionType,
    );

void main() {
  group('SessionSummary.sessionType', () {
    test('mặc định là learn', () {
      expect(makeSummary().sessionType, SessionType.learn);
    });

    test('gán review được giữ nguyên', () {
      expect(makeSummary(sessionType: SessionType.review).sessionType,
          SessionType.review);
    });

    test('equality bao gồm sessionType', () {
      final review = makeSummary(sessionType: SessionType.review);
      expect(makeSummary() == review, isFalse);
      expect(makeSummary(), makeSummary());
    });

    test('hashCode phụ thuộc sessionType', () {
      final review = makeSummary(sessionType: SessionType.review);
      expect(makeSummary().hashCode == review.hashCode, isFalse);
    });

    test('toString có type', () {
      expect(makeSummary().toString(), contains('type'));
    });

    test('gán quiz được giữ nguyên', () {
      expect(makeSummary(sessionType: SessionType.quiz).sessionType,
          SessionType.quiz);
    });

    test('equality/hashCode bao gồm quiz', () {
      final quiz = makeSummary(sessionType: SessionType.quiz);
      expect(makeSummary() == quiz, isFalse);
      expect(makeSummary().hashCode == quiz.hashCode, isFalse);
      expect(quiz, makeSummary(sessionType: SessionType.quiz));
    });
  });
}
