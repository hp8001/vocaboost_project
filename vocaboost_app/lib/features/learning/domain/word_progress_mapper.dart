import 'package:fsrs/fsrs.dart' as fsrs;

import '../../../core/constants/fsrs_constants.dart';
import 'fsrs_service.dart';
import 'word_progress.dart';

/// Ánh xạ hai chiều thẻ FSRS ↔ WordProgress + quy tắc ôn tập của app.
///
/// Thuần Dart — không import Flutter/Firebase. WordProgress không có field
/// `step`; không có bước học (learningSteps/relearningSteps rỗng) nên thẻ luôn
/// ở Review sau lần ôn đầu.
abstract final class WordProgressMapper {
  WordProgressMapper._();

  /// Ôn tập một từ. [current] == null → từ chưa học: tạo WordProgress mới.
  ///
  /// [rating] 1–4 (Again/Hard/Good/Easy); ngoài khoảng → ArgumentError.
  /// [now] được chuẩn hóa về UTC. correctReviews tăng khi rating ∈ {Hard, Good,
  /// Easy} (Quyết định P6A (c)).
  static WordProgress applyReview(
    WordProgress? current, {
    required String wordId,
    required String topicId,
    required int rating,
    required DateTime now,
    FsrsService? service,
  }) {
    final utcNow = now.toUtc();
    final svc = service ?? FsrsService();

    if (current != null &&
        (current.wordId != wordId || current.topicId != topicId)) {
      throw ArgumentError(
        'current.wordId/topicId ($wordId/$topicId) không khớp với WordProgress '
        '(wordId=${current.wordId}, topicId=${current.topicId}).',
      );
    }

    if (current == null) {
      final card = svc.newCard(
        cardId: FsrsService.stableCardId(wordId),
        due: utcNow,
      );
      final result = svc.review(card, rating, utcNow);
      return fromCard(
        result.card,
        wordId: wordId,
        topicId: topicId,
        rating: rating,
        totalReviews: 1,
        correctReviews: rating >= FsrsConstants.correctMinRating ? 1 : 0,
        pronunciationBestScore: 0.0,
        lastPronunciationConfidence: null,
      );
    }

    final card = toCard(current);
    final result = svc.review(card, rating, utcNow);
    return fromCard(
      result.card,
      wordId: wordId,
      topicId: topicId,
      rating: rating,
      totalReviews: current.totalReviews + 1,
      correctReviews: current.correctReviews + (rating >= FsrsConstants.correctMinRating ? 1 : 0),
      pronunciationBestScore: current.pronunciationBestScore,
      lastPronunciationConfidence: current.lastPronunciationConfidence,
    );
  }

  /// Tạo WordProgress từ thẻ đã ôn tập (stability/difficulty không null).
  static WordProgress fromCard(
    fsrs.Card card, {
    required String wordId,
    required String topicId,
    required int rating,
    required int totalReviews,
    required int correctReviews,
    required double pronunciationBestScore,
    double? lastPronunciationConfidence,
  }) {
    final stability = card.stability;
    final difficulty = card.difficulty;
    if (stability == null || difficulty == null) {
      throw StateError(
        'Thẻ chưa được ôn tập (stability/difficulty null) — '
        'không thể tạo WordProgress.',
      );
    }
    return WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: stability,
      difficulty: difficulty,
      nextReviewDate: card.due,
      lastReviewDate: card.lastReview,
      totalReviews: totalReviews,
      correctReviews: correctReviews,
      state: _stateName(card.state),
      lastRating: rating,
      pronunciationBestScore: pronunciationBestScore,
      isWeak: isWeakFor(difficulty, totalReviews),
      lastPronunciationConfidence: lastPronunciationConfidence,
    );
  }

  /// Tái tạo thẻ FSRS từ WordProgress.
  ///
  /// Schema không lưu `step` → dựng lại: review → null, learning/relearning → 0
  /// (phòng thủ, nhánh không bao giờ chạy với cấu hình steps rỗng của app).
  static fsrs.Card toCard(WordProgress progress) {
    final state = _state(progress.state);
    return fsrs.Card(
      cardId: FsrsService.stableCardId(progress.wordId),
      state: state,
      step: state == fsrs.State.review ? null : 0,
      stability: progress.stability,
      difficulty: progress.difficulty,
      due: progress.nextReviewDate,
      lastReview: progress.lastReviewDate,
    );
  }

  /// Heuristic từ yếu của app (không thuộc FSRS): difficulty > 7.0
  /// và totalReviews >= 3 (dùng giá trị SAU khi cập nhật).
  static bool isWeakFor(double difficulty, int totalReviews) {
    return difficulty > FsrsConstants.weakDifficultyThreshold &&
        totalReviews >= FsrsConstants.weakMinReviews;
  }

  static String _stateName(fsrs.State state) => switch (state) {
    fsrs.State.learning => 'learning',
    fsrs.State.review => 'review',
    fsrs.State.relearning => 'relearning',
  };

  static fsrs.State _state(String name) => switch (name) {
    'learning' => fsrs.State.learning,
    'review' => fsrs.State.review,
    'relearning' => fsrs.State.relearning,
    _ => throw FormatException(
      'Trạng thái word_progress không hợp lệ: $name. Chỉ chấp nhận '
      'learning/review/relearning; new không bao giờ được lưu (từ chưa '
      'học = chưa có tài liệu word_progress).',
    ),
  };
}
