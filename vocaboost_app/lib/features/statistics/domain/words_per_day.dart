import '../../../core/constants/statistics_constants.dart';
import '../../../core/utils/date_utils.dart';
import '../../learning/domain/session_summary.dart';
import 'study_session.dart';

/// Số từ học/ôn của MỘT ngày lịch theo giờ Việt Nam (UTC+7).
///
/// [day] là thời điểm 00:00 UTC+7 của ngày đó dưới dạng [DateTime] UTC
/// (giá trị trả về của `startOfVietnamDayUtc`).
class DayWordCount {
  const DayWordCount({
    required this.day,
    required this.learned,
    required this.reviewed,
  });

  final DateTime day;

  /// Số phiên học từ mới (sessionType = learn) của ngày.
  final int learned;

  /// Số phiên ôn tập (sessionType = review/quiz) của ngày.
  final int reviewed;
}

/// Thống kê số từ mới (learn) và từ ôn tập (review) theo từng ngày UTC+7.
///
/// - Phiên `pronunciation` bị bỏ qua (không học từ mới, không ôn tập).
/// - Phiên `quiz` được ghi xuống Firestore với sessionType = 'review' → tính vào
///   chuỗi review (kiểu `SessionType.quiz` vẫn được tính như review).
/// - sessionType lạ (ngoài learn/review/quiz/pronunciation) bị bỏ qua, không crash.
/// - Phiên nằm ngoài cửa sổ [days] ngày (tính đến hôm nay) bị bỏ qua.
/// - Kết quả luôn có đúng [days] phần tử, cũ → mới; ngày trống = 0.
abstract final class WordsPerDay {
  WordsPerDay._();

  static List<DayWordCount> perDay({
    required List<StudySession> sessions,
    required DateTime now,
    int days = StatisticsConstants.wordsPerDayWindow7Days,
  }) {
    if (days <= 0) return const [];
    final today = startOfVietnamDayUtc(now);
    final windowStart = today.subtract(Duration(days: days - 1));
    final learned = List<int>.filled(days, 0);
    final reviewed = List<int>.filled(days, 0);

    for (final s in sessions) {
      if (s.sessionType == SessionType.pronunciation.name) continue;
      final index =
          vietnamDayDifference(startOfVietnamDayUtc(s.date), windowStart);
      if (index < 0 || index >= days) continue;
      if (s.sessionType == SessionType.learn.name) {
        learned[index]++;
      } else if (s.sessionType == SessionType.review.name ||
          s.sessionType == SessionType.quiz.name) {
        reviewed[index]++;
      }
      // sessionType lạ → bỏ qua (không crash, không tính).
    }

    return List<DayWordCount>.generate(
      days,
      (i) => DayWordCount(
        day: windowStart.add(Duration(days: i)),
        learned: learned[i],
        reviewed: reviewed[i],
      ),
    );
  }
}
