import 'package:fsrs/fsrs.dart' as fsrs;

import '../../../core/constants/fsrs_constants.dart';

/// Lớp domain bọc gói `fsrs` (2.0.1, thuật toán FSRS-6).
///
/// Thuần Dart — không import Flutter/Firebase. Mọi hàm nhận [now] là tham số
/// UTC và KHÔNG tự gọi DateTime.now() bên trong.
class FsrsService {
  FsrsService({fsrs.Scheduler? scheduler})
    : _scheduler =
          scheduler ??
          fsrs.Scheduler(
            desiredRetention: FsrsConstants.desiredRetention,
            learningSteps: FsrsConstants.learningSteps,
            relearningSteps: FsrsConstants.relearningSteps,
            maximumInterval: FsrsConstants.maximumInterval,
            enableFuzzing: FsrsConstants.enableFuzzing,
          );

  final fsrs.Scheduler _scheduler;

  /// Tạo thẻ mới: stability/difficulty null, state learning, step 0.
  fsrs.Card newCard({required int cardId, DateTime? due}) {
    return fsrs.Card(cardId: cardId, due: due?.toUtc());
  }

  /// Ôn tập thẻ với [rating] 1–4 tại [now] (UTC). Trả về thẻ mới + log.
  ///
  /// Ném ArgumentError nếu [rating] ngoài 1–4 hoặc [now] không phải UTC.
  ({fsrs.Card card, fsrs.ReviewLog reviewLog}) review(
    fsrs.Card card,
    int rating,
    DateTime now,
  ) {
    return _scheduler.reviewCard(
      card,
      _ratingFromInt(rating),
      reviewDateTime: now.toUtc(),
    );
  }

  /// Xác suất ghi nhớ hiện tại của thẻ tại [now] (UTC).
  double retrievability(fsrs.Card card, DateTime now) {
    return _scheduler.getCardRetrievability(card, currentDateTime: now.toUtc());
  }

  /// Ánh xạ rating app (1–4) ↔ Rating của gói. Ngoài 1–4 → ArgumentError.
  static fsrs.Rating _ratingFromInt(int rating) {
    return switch (rating) {
      1 => fsrs.Rating.again,
      2 => fsrs.Rating.hard,
      3 => fsrs.Rating.good,
      4 => fsrs.Rating.easy,
      _ => throw ArgumentError.value(
        rating,
        'rating',
        'Rating phải trong 1–4.',
      ),
    };
  }

  /// Tạo cardId ổn định (deterministic) từ wordId — FNV-1a 32-bit.
  ///
  /// KHÔNG dùng String.hashCode vì Dart không đảm bảo ổn định giữa các lần
  /// chạy. cardId không tham gia seed fuzzing của gói.
  static int stableCardId(String wordId) {
    var hash = 0x811c9dc5;
    for (final unit in wordId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }
}
