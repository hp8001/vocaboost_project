/// Tính XP phát âm cho một từ trong một phiên (thuần Dart).
///
/// Quy tắc P9-4 (đã chốt): chỉ thưởng khi MỨC (tier) tăng so với kỷ lục trước
/// phiên; mỗi từ tối đa 15 XP phát âm trong cả đời; đọc lặp cùng mức không thêm
/// XP. Chỉ dùng hằng số có sẵn (PronunciationConstants qua xpForTier/tierForScore).
library;

import 'pronunciation_score.dart';

/// Trả XP kiếm được khi phiên này đạt [sessionBestScore] với kỷ lục cũ là
/// [previousBestScore] (điểm đã làm tròn, 0–100).
///
/// - [sessionBestScore] <= [previousBestScore] → 0 (không thưởng).
/// - Ngược lại: XP = XP(tier(sessionBestScore)) − XP(tier(previousBestScore)),
///   với previousBestScore <= 0 coi như needsWork (XP 0); kẹp không âm.
int pronunciationXpForWord({
  required int previousBestScore,
  required int sessionBestScore,
}) {
  if (sessionBestScore <= previousBestScore) return 0;
  final previousTier = previousBestScore <= 0
      ? PronunciationTier.needsWork
      : tierForScore(previousBestScore.toDouble());
  final gain = xpForTier(tierForScore(sessionBestScore.toDouble())) -
      xpForTier(previousTier);
  return gain < 0 ? 0 : gain;
}
