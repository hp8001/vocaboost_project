import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/gamification/data/reschedule_after_session_sink.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';
import 'package:vocaboost_app/features/learning/domain/study_session_sink.dart';

class _RecordingSink implements StudySessionSink {
  final List<SessionSummary> accepted = [];
  Object? throwOnAccept;

  @override
  Future<void> accept(SessionSummary summary) async {
    if (throwOnAccept != null) throw throwOnAccept!;
    accepted.add(summary);
  }
}

SessionSummary _summary() => SessionSummary(
      startedAt: DateTime.utc(2026, 12, 10, 1, 0),
      finishedAt: DateTime.utc(2026, 12, 10, 1, 5),
      wordsStudied: 5,
      correctCount: 4,
      incorrectCount: 1,
      ratingCounts: const {},
      sessionType: SessionType.review,
    );

void main() {
  group('RescheduleAfterSessionSink (decorator)', () {
    test('accept chờ inner xong rồi mới gọi onAccepted', () async {
      final inner = _RecordingSink();
      var onAcceptedCalls = 0;
      final sink = RescheduleAfterSessionSink(
        inner: inner,
        onAccepted: () async => onAcceptedCalls++,
      );

      await sink.accept(_summary());

      expect(inner.accepted, hasLength(1));
      expect(onAcceptedCalls, 1);
    });

    test('inner ném lỗi → accept ném lên, onAccepted không được gọi', () async {
      final inner = _RecordingSink()..throwOnAccept = StateError('ghi thất bại');
      var onAcceptedCalls = 0;
      final sink = RescheduleAfterSessionSink(
        inner: inner,
        onAccepted: () async => onAcceptedCalls++,
      );

      await expectLater(sink.accept(_summary()), throwsA(isA<StateError>()));
      expect(onAcceptedCalls, 0);
    });

    test('onAccepted ném lỗi → bị nuốt, accept vẫn hoàn tất', () async {
      final inner = _RecordingSink();
      final sink = RescheduleAfterSessionSink(
        inner: inner,
        onAccepted: () async => throw StateError('boom'),
      );

      await sink.accept(_summary());

      expect(inner.accepted, hasLength(1));
    });
  });
}
