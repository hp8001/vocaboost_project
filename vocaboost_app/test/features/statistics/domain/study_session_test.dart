import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/statistics/domain/study_session.dart';

void main() {
  final date = DateTime.utc(2026, 11, 17, 10, 0);

  StudySession buildSession() => StudySession(
        date: date,
        wordsStudied: 10,
        correctCount: 8,
        incorrectCount: 2,
        xpEarned: 40,
        durationSeconds: 300,
        sessionType: 'learn',
      );

  Map<String, dynamic> sessionMap() => <String, dynamic>{
        'date': date,
        'wordsStudied': 10,
        'correctCount': 8,
        'incorrectCount': 2,
        'xpEarned': 40,
        'durationSeconds': 300,
        'sessionType': 'learn',
      };

  group('StudySession', () {
    test('round-trip toMap → fromMap giữ nguyên instance', () {
      final session = buildSession();
      expect(StudySession.fromMap(session.toMap()), session);
    });

    test('fromMap → toMap ổn định', () {
      final map = sessionMap();
      expect(StudySession.fromMap(map).toMap(), map);
    });

    test('chuyển DateTime có offset về UTC', () {
      final map = sessionMap()
        ..['date'] = DateTime.parse('2026-11-17T17:00:00+07:00');
      final session = StudySession.fromMap(map);
      expect(session.date, DateTime.utc(2026, 11, 17, 10, 0));
      expect(session.date.isUtc, isTrue);
    });

    test('thiếu field bắt buộc ném FormatException', () {
      expect(
        () => StudySession.fromMap({...sessionMap()..remove('sessionType')}),
        throwsFormatException,
      );
    });
  });
}
