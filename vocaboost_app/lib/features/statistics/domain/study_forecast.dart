import '../../../core/constants/statistics_constants.dart';
import '../../../core/utils/date_utils.dart';

/// Kết quả dự báo ngày học hết từ vựng (plan v33 > project_plan tuần 13:
/// "Implement study forecast").
sealed class StudyForecast {
  const StudyForecast();
}

/// Chưa đủ dữ liệu: chưa học từ nào (learned == 0) hoặc chưa có ngày học đầu
/// tiên (firstStudyDate == null).
final class NotEnoughData extends StudyForecast {
  const NotEnoughData();
}

/// Đã học hết mục tiêu (số từ còn lại ≤ 0).
final class Completed extends StudyForecast {
  const Completed();
}

/// Ước lượng: còn [remainingWords] từ, với tốc độ [avgPerDay] từ/ngày sẽ hoàn
/// thành sau [daysRemaining] ngày (kể từ hôm nay), tức ngày [estimatedDate]
/// (đầu ngày UTC+7). [isFarFuture] = true khi [daysRemaining] > 365.
final class Estimate extends StudyForecast {
  const Estimate({
    required this.avgPerDay,
    required this.remainingWords,
    required this.daysRemaining,
    required this.estimatedDate,
    required this.isFarFuture,
  });

  /// Tốc độ trung bình (double — chỉ dùng để hiển thị); mọi tính toán thời
  /// gian dùng số nguyên.
  final double avgPerDay;

  final int remainingWords;
  final int daysRemaining;

  /// Ngày dự báo hoàn thành: 00:00 UTC+7 dưới dạng [DateTime] UTC.
  final DateTime estimatedDate;

  final bool isFarFuture;
}

/// Engine dự báo thuần.
abstract final class StudyForecastEngine {
  StudyForecastEngine._();

  /// [targetWords] = tổng từ active (truyền vào, không thêm field schema).
  /// [learned] = số WordProgress thuộc từ active (không dùng users.totalWordsLearned).
  /// [firstStudyDate] = ngày phiên sớm nhất (truyền vào).
  static StudyForecast forecast({
    required int targetWords,
    required int learned,
    DateTime? firstStudyDate,
    required DateTime now,
  }) {
    if (learned == 0 || firstStudyDate == null) {
      return const NotEnoughData();
    }

    final today = startOfVietnamDayUtc(now);
    final firstDay = startOfVietnamDayUtc(firstStudyDate);
    // daysSinceStart = số ngày lịch UTC+7 từ firstStudyDate đến hôm nay,
    // tính cả hôm nay, tối thiểu 1.
    final elapsed = vietnamDayDifference(today, firstDay) + 1;
    final daysSinceStart = elapsed < 1 ? 1 : elapsed;

    final remaining = targetWords - learned;
    if (remaining <= 0) return const Completed();

    // daysRemaining = ceil(remaining * daysSinceStart / learned) — tính bằng
    // số nguyên để tránh sai số float: (a + b - 1) ~/ b.
    final daysRemaining = (remaining * daysSinceStart + learned - 1) ~/ learned;
    final isFarFuture =
        daysRemaining > StatisticsConstants.studyForecastFarFutureDays;
    final avgPerDay = learned / daysSinceStart;

    return Estimate(
      avgPerDay: avgPerDay,
      remainingWords: remaining,
      daysRemaining: daysRemaining,
      estimatedDate: today.add(Duration(days: daysRemaining)),
      isFarFuture: isFarFuture,
    );
  }
}
