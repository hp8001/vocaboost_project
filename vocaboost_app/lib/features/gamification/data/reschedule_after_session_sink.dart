import 'dart:async';

import '../../learning/domain/session_summary.dart';
import '../../learning/domain/study_session_sink.dart';

/// [StudySessionSink] decorator: đẩy summary xuống [inner] (ghi Firestore) xong
/// rồi mới fire-and-forget [onAccepted] (thường là reschedule nhắc học). Không
/// sửa logic thưởng của [inner] (P10-5).
class RescheduleAfterSessionSink implements StudySessionSink {
  RescheduleAfterSessionSink({required this.inner, required this.onAccepted});

  final StudySessionSink inner;
  final Future<void> Function() onAccepted;

  @override
  Future<void> accept(SessionSummary summary) async {
    await inner.accept(summary);
    unawaited(() async {
      try {
        await onAccepted();
      } catch (_) {
        // Best-effort: im lặng.
      }
    }());
  }
}
