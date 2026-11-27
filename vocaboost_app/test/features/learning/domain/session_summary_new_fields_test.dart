import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/session_summary.dart';

SessionSummary makeSummary({
  int dueCorrectCount = 0,
  String? topicId,
  bool topicCompleted = false,
}) =>
    SessionSummary(
      startedAt: DateTime.utc(2026, 11, 27, 8),
      finishedAt: DateTime.utc(2026, 11, 27, 8, 5),
      wordsStudied: 3,
      correctCount: 2,
      incorrectCount: 1,
      ratingCounts: const {3: 2},
      dueCorrectCount: dueCorrectCount,
      topicId: topicId,
      topicCompleted: topicCompleted,
    );

void main() {
  group('SessionSummary — field mới P8-1a', () {
    test('giá trị mặc định: dueCorrectCount 0, topicId null, topicCompleted false',
        () {
      final s = makeSummary();
      expect(s.dueCorrectCount, 0);
      expect(s.topicId, isNull);
      expect(s.topicCompleted, isFalse);
    });

    test('equality/hashCode bao gồm dueCorrectCount', () {
      expect(makeSummary() == makeSummary(dueCorrectCount: 2), isFalse);
      expect(
        makeSummary(dueCorrectCount: 2),
        makeSummary(dueCorrectCount: 2),
      );
      expect(
        makeSummary(dueCorrectCount: 2).hashCode,
        makeSummary(dueCorrectCount: 2).hashCode,
      );
    });

    test('equality/hashCode bao gồm topicId', () {
      expect(makeSummary() == makeSummary(topicId: 'family'), isFalse);
      expect(makeSummary(topicId: 'family'), makeSummary(topicId: 'family'));
      expect(
        makeSummary(topicId: 'family').hashCode,
        makeSummary(topicId: 'family').hashCode,
      );
      expect(
        makeSummary(topicId: 'family') == makeSummary(topicId: 'work'),
        isFalse,
      );
    });

    test('equality/hashCode bao gồm topicCompleted', () {
      expect(makeSummary() == makeSummary(topicCompleted: true), isFalse);
      expect(
        makeSummary(topicCompleted: true),
        makeSummary(topicCompleted: true),
      );
      expect(
        makeSummary(topicCompleted: true).hashCode,
        makeSummary(topicCompleted: true).hashCode,
      );
    });

    test('toString chứa field mới', () {
      expect(makeSummary().toString(), contains('dueCorrectCount'));
      expect(makeSummary().toString(), contains('topicId'));
      expect(makeSummary(topicCompleted: true).toString(), contains('topicCompleted'));
    });

    test('thay đổi field mới không ảnh hưởng field cũ', () {
      final base = makeSummary();
      final changed = makeSummary(dueCorrectCount: 1, topicId: 'family');
      expect(base.wordsStudied, changed.wordsStudied);
      expect(base.correctCount, changed.correctCount);
      expect(base.sessionType, changed.sessionType);
    });
  });
}
