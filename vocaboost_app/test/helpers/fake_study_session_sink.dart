import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/learning/domain/study_session_sink.dart';

/// Fake [StudySessionSink] ghi nhận các summary đã được đẩy vào.
class FakeStudySessionSink implements StudySessionSink {
  final List<SessionSummary> accepted = [];

  @override
  Future<void> accept(SessionSummary summary) async {
    accepted.add(summary);
  }
}
