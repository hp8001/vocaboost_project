import 'session_summary.dart';

/// “Ổ cắm” xuất [SessionSummary] sau một phiên học.
///
/// P7a-1 dùng bản mặc định [NoopStudySessionSink] (không làm gì).
/// P8 sẽ thay bằng writer thật ghi `users/{uid}/sessions`.
abstract interface class StudySessionSink {
  Future<void> accept(SessionSummary summary);
}

/// Bản mặc định: không làm gì (hook cho P8).
class NoopStudySessionSink implements StudySessionSink {
  const NoopStudySessionSink();

  @override
  Future<void> accept(SessionSummary summary) async {}
}
