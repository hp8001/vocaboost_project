import 'package:vocaboost_app/features/statistics/domain/study_session.dart';
import 'package:vocaboost_app/features/statistics/domain/study_session_reader.dart';

/// Fake [StudySessionReader] cho test provider/màn hình (P10-2).
class FakeStudySessionReader implements StudySessionReader {
  FakeStudySessionReader({
    this.sessions = const [],
    this.firstSessionDate,
    this.errorToThrow,
  });

  List<StudySession> sessions;
  DateTime? firstSessionDate;
  Object? errorToThrow;

  int fetchSinceCalls = 0;
  int fetchFirstSessionDateCalls = 0;

  /// `since` của lần gọi fetchSince cuối cùng (để test biên cửa sổ).
  DateTime? lastSince;

  /// Nếu set, giả lập giới hạn của Firestore (cắt phần cũ).
  int? simulatedLimit;

  @override
  Future<List<StudySession>> fetchSince({
    required String uid,
    required DateTime since,
  }) async {
    fetchSinceCalls++;
    lastSince = since;
    final e = errorToThrow;
    if (e != null) throw e;
    var result = sessions.where((s) => !s.date.isBefore(since)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final limit = simulatedLimit;
    if (limit != null && result.length > limit) {
      result = result.sublist(result.length - limit);
    }
    return result;
  }

  @override
  Future<DateTime?> fetchFirstSessionDate({required String uid}) async {
    fetchFirstSessionDateCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    return firstSessionDate;
  }
}

/// Phiên học mẫu cho test.
StudySession makeStudySession(
  DateTime date, {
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
