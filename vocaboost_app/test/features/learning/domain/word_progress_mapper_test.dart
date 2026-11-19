import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:vocaboost_app/features/learning/domain/fsrs_service.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress_mapper.dart';

import 'package:vocaboost_app/core/constants/fsrs_constants.dart';

void main() {
  final t0 = DateTime.utc(2026, 11, 19, 8, 0);

  WordProgress progress({
    double difficulty = 6.4,
    int totalReviews = 4,
    int correctReviews = 3,
    String state = 'review',
  }) => WordProgress(
    wordId: 'w1',
    topicId: 'family',
    stability: 2.5,
    difficulty: difficulty,
    nextReviewDate: DateTime.utc(2026, 11, 25),
    lastReviewDate: DateTime.utc(2026, 11, 18),
    totalReviews: totalReviews,
    correctReviews: correctReviews,
    state: state,
    lastRating: 3,
    pronunciationBestScore: 85.5,
    isWeak: WordProgressMapper.isWeakFor(difficulty, totalReviews),
    lastPronunciationConfidence: 0.87,
  );

  group('applyReview — lần đầu từ null', () {
    test(
      'totalReviews=1, correctReviews theo (c), state review, field mới',
      () {
        final ratings = {'Again': 1, 'Hard': 2, 'Good': 3, 'Easy': 4};
        for (final entry in ratings.entries) {
          final wp = WordProgressMapper.applyReview(
            null,
            wordId: 'w1',
            topicId: 'family',
            rating: entry.value,
            now: t0,
          );
          expect(wp.totalReviews, 1, reason: entry.key);
          expect(
            wp.correctReviews,
            entry.value >= 2 ? 1 : 0,
            reason: entry.key,
          );
          expect(wp.state, 'review', reason: entry.key);
          expect(wp.lastRating, entry.value, reason: entry.key);
          expect(wp.nextReviewDate.isAfter(t0), isTrue, reason: entry.key);
          expect(wp.lastReviewDate, t0);
          expect(wp.pronunciationBestScore, 0.0);
          expect(wp.lastPronunciationConfidence, isNull);
          expect(wp.isWeak, isFalse);
        }
      },
    );

    test('rating 0 và 5 → ArgumentError', () {
      for (final rating in [0, 5]) {
        expect(
          () => WordProgressMapper.applyReview(
            null,
            wordId: 'w1',
            topicId: 'family',
            rating: rating,
            now: t0,
          ),
          throwsArgumentError,
        );
      }
    });
  });

  group('applyReview — lần hai (đã có tiến độ)', () {
    test('totalReviews+1, correctReviews chỉ tăng khi rating ≥ 2, giữ field phát âm', () {
      final current = progress(totalReviews: 4, correctReviews: 3);
      final wp = WordProgressMapper.applyReview(
        current,
        wordId: current.wordId,
        topicId: current.topicId,
        rating: 3,
        now: current.nextReviewDate,
      );
      expect(wp.totalReviews, 5);
      expect(wp.correctReviews, 4);
      expect(wp.pronunciationBestScore, 85.5);
      expect(wp.lastPronunciationConfidence, 0.87);

      final again = WordProgressMapper.applyReview(
        current,
        wordId: current.wordId,
        topicId: current.topicId,
        rating: 1,
        now: current.nextReviewDate,
      );
      expect(again.totalReviews, 5);
      expect(again.correctReviews, 3);
    });

    test('nextReviewDate luôn sau lastReviewDate', () {
      final current = progress();
      final wp = WordProgressMapper.applyReview(
        current,
        wordId: current.wordId,
        topicId: current.topicId,
        rating: 3,
        now: current.nextReviewDate,
      );
      expect(wp.nextReviewDate.isAfter(wp.lastReviewDate!), isTrue);
    });
  });

  group('Ánh xạ hai chiều thẻ ↔ WordProgress', () {
    test('round-trip state review: field FSRS giữ nguyên, step null', () {
      final service = FsrsService();
      final r = service.review(
        service.newCard(cardId: FsrsService.stableCardId('w1')),
        3,
        t0,
      );
      final wp = WordProgressMapper.fromCard(
        r.card,
        wordId: 'w1',
        topicId: 'family',
        rating: 3,
        totalReviews: 1,
        correctReviews: 1,
        pronunciationBestScore: 0.0,
      );
      final back = WordProgressMapper.toCard(wp);
      expect(back.stability, wp.stability);
      expect(back.difficulty, wp.difficulty);
      expect(back.due, wp.nextReviewDate);
      expect(back.lastReview, wp.lastReviewDate);
      expect(back.state, fsrs.State.review);
      expect(back.step, isNull);
      expect(back.cardId, FsrsService.stableCardId('w1'));
    });

    test('state learning → dựng lại step 0 (phòng thủ)', () {
      final back = WordProgressMapper.toCard(progress(state: 'learning'));
      expect(back.state, fsrs.State.learning);
      expect(back.step, 0);
    });

    test('state relearning → dựng lại step 0', () {
      final back = WordProgressMapper.toCard(progress(state: 'relearning'));
      expect(back.state, fsrs.State.relearning);
      expect(back.step, 0);
    });

    test('state new hoặc chuỗi lạ → FormatException kèm thông điệp rõ', () {
      expect(
        () => WordProgressMapper.toCard(progress(state: 'new')),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('word_progress'),
          ),
        ),
      );
      expect(
        () => WordProgressMapper.toCard(progress(state: 'xyz')),
        throwsFormatException,
      );
    });

    test(
      'fromCard với thẻ chưa ôn (stability/difficulty null) → StateError',
      () {
        final card = FsrsService().newCard(cardId: 1);
        expect(
          () => WordProgressMapper.fromCard(
            card,
            wordId: 'w1',
            topicId: 'family',
            rating: 3,
            totalReviews: 1,
            correctReviews: 1,
            pronunciationBestScore: 0.0,
          ),
          throwsStateError,
        );
      },
    );
  });

  group('isWeak', () {
    test('biên thuần: difficulty 7.0/7.01 và totalReviews 2/3', () {
      expect(WordProgressMapper.isWeakFor(7.0, 3), isFalse);
      expect(WordProgressMapper.isWeakFor(7.01, 3), isTrue);
      expect(WordProgressMapper.isWeakFor(7.0, 2), isFalse);
      expect(WordProgressMapper.isWeakFor(7.0, 4), isFalse);
      expect(WordProgressMapper.isWeakFor(8.0, 2), isFalse);
      expect(WordProgressMapper.isWeakFor(8.0, 3), isTrue);
    });

    test(
      'applyReview dùng giá trị SAU cập nhật (difficulty/totalReviews mới)',
      () {
        final high = progress(difficulty: 9.0, totalReviews: 2);
        final afterHigh = WordProgressMapper.applyReview(
          high,
          wordId: high.wordId,
          topicId: high.topicId,
          rating: 3,
          now: high.nextReviewDate,
        );
        expect(afterHigh.totalReviews, 3);
        expect(afterHigh.difficulty, greaterThan(7.0));
        expect(afterHigh.isWeak, isTrue);
        expect(
          afterHigh.isWeak,
          WordProgressMapper.isWeakFor(
            afterHigh.difficulty,
            afterHigh.totalReviews,
          ),
        );

        final low = progress(difficulty: 5.0, totalReviews: 3);
        final afterLow = WordProgressMapper.applyReview(
          low,
          wordId: low.wordId,
          topicId: low.topicId,
          rating: 3,
          now: low.nextReviewDate,
        );
        expect(afterLow.totalReviews, 4);
        expect(afterLow.difficulty, lessThan(7.0));
        expect(afterLow.isWeak, isFalse);
      },
    );
  });

  group('R tại ngày đến hạn ≈ desiredRetention', () {
    test('chuỗi Good đạt stability ≥ 5, R tại due ≈ 0.9 (±0.03)', () {
      final service = FsrsService();
      var now = DateTime.utc(2026, 11, 1, 8, 0);
      var card = service.newCard(cardId: FsrsService.stableCardId('w-chain'));
      // Lần review đầu từ thẻ mới (stability/difficulty null trước đó).
      card = service.review(card, 3, now).card;
      var reviews = 1;
      now = card.due;
      while (card.stability! < 5.0 && reviews < 20) {
        card = service.review(card, 3, now).card;
        reviews++;
        now = card.due;
      }
      expect(reviews, greaterThanOrEqualTo(2));
      final rAtDue = service.retrievability(card, card.due);
      expect(
        rAtDue,
        closeTo(0.9, 0.015),
        reason: 'S=${card.stability}, due=${card.due}, R=$rAtDue',
      );
    });
  });

  group('applyReview — kiểm tra tham số', () {
    test('current không khớp wordId/topicId → ArgumentError', () {
      final current = progress();
      expect(
        () => WordProgressMapper.applyReview(
          current,
          wordId: 'other-word',
          topicId: 'family',
          rating: 3,
          now: current.nextReviewDate,
        ),
        throwsArgumentError,
      );
      expect(
        () => WordProgressMapper.applyReview(
          current,
          wordId: current.wordId,
          topicId: 'other-topic',
          rating: 3,
          now: current.nextReviewDate,
        ),
        throwsArgumentError,
      );
    });

    test('FsrsConstants.correctMinRating = 2', () {
      expect(FsrsConstants.correctMinRating, 2);
    });
  });
}
