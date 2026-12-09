import 'dart:math' as math;

import '../../../core/constants/statistics_constants.dart';
import '../../learning/domain/word_progress.dart';

/// Kết quả trung bình điểm phát âm.
class AveragePronunciationResult {
  const AveragePronunciationResult({
    required this.averageBestScore,
    required this.practicedWordsCount,
  });

  /// Trung bình điểm TỐT NHẤT (`pronunciationBestScore`) của các từ đã luyện,
  /// làm tròn [StatisticsConstants.averagePronunciationRoundDigits] chữ số.
  ///
  /// Lưu ý: đây là trung bình ĐIỂM TỐT NHẤT từng từ, KHÔNG phải trung bình
  /// điểm của mọi lượt luyện (mỗi từ chỉ đóng góp 1 giá trị tốt nhất).
  /// Null khi không có từ nào đã luyện.
  final double? averageBestScore;

  /// Số từ đã luyện (có pronunciationBestScore > 0).
  final int practicedWordsCount;
}

/// Trung bình điểm phát âm trong danh sách tiến độ.
abstract final class AveragePronunciation {
  AveragePronunciation._();

  static AveragePronunciationResult average({
    required List<WordProgress> progress,
  }) {
    var sum = 0.0;
    var count = 0;
    for (final p in progress) {
      if (p.pronunciationBestScore > StatisticsConstants.pronunciationScoreFloor) {
        sum += p.pronunciationBestScore;
        count++;
      }
    }
    if (count == 0) {
      return const AveragePronunciationResult(
        averageBestScore: null,
        practicedWordsCount: 0,
      );
    }
    final raw = sum / count;
    final factor = math
        .pow(
          StatisticsConstants.roundingBaseTen,
          StatisticsConstants.averagePronunciationRoundDigits,
        )
        .toDouble();
    final rounded = (raw * factor).round() / factor;
    return AveragePronunciationResult(
      averageBestScore: rounded,
      practicedWordsCount: count,
    );
  }
}
