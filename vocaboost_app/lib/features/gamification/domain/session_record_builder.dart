import 'dart:math' as math;

import '../../../core/constants/gamification_constants.dart';
import '../../learning/domain/session_summary.dart';
import '../../statistics/domain/study_session.dart';
import 'xp_calculator.dart';

/// Dựng bản ghi phiên (users/{uid}/sessions/{sessionId}) từ [SessionSummary].
///
/// Khớp ràng buộc firestore.rules:
/// - sessionType `quiz` → 'review' (rules chỉ nhận learn/review/pronunciation).
/// - date = finishedAt (UTC).
/// - durationSeconds = (finishedAt − startedAt).inSeconds, kẹp vào
///   [wordsStudied, maxSessionDurationSeconds].
/// - wordsStudied < 1 → trả null (không tạo bản ghi).
/// - Đúng 7 trường; xpEarned chỉ là XP từ từ vựng (không gồm thưởng).
class SessionRecordBuilder {
  const SessionRecordBuilder();

  StudySession? build(SessionSummary summary) {
    if (summary.wordsStudied < 1) return null;

    final rawDuration =
        summary.finishedAt.difference(summary.startedAt).inSeconds;
    final clampedDuration = math.max(
      summary.wordsStudied,
      math.min(rawDuration, GamificationConstants.maxSessionDurationSeconds),
    );

    return StudySession(
      date: summary.finishedAt,
      wordsStudied: summary.wordsStudied,
      correctCount: summary.correctCount,
      incorrectCount: summary.incorrectCount,
      xpEarned: const XpCalculator().xpForSession(summary),
      durationSeconds: clampedDuration,
      sessionType: summary.sessionType == SessionType.quiz
          ? 'review'
          : summary.sessionType.name,
    );
  }
}
