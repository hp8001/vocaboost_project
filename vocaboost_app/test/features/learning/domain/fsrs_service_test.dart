import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:vocaboost_app/features/learning/domain/fsrs_service.dart';

void main() {
  final t0 = DateTime.utc(2026, 11, 19, 8, 0);

  group('FsrsService.newCard', () {
    test('thẻ mới: learning, step 0, stability/difficulty null', () {
      final card = FsrsService().newCard(cardId: 42);
      expect(card.state, fsrs.State.learning);
      expect(card.step, 0);
      expect(card.stability, isNull);
      expect(card.difficulty, isNull);
      expect(card.cardId, 42);
      expect(card.lastReview, isNull);
      expect(card.due.isUtc, isTrue);
    });
  });

  group('FsrsService.review — rating', () {
    final service = FsrsService();

    test('rating 0 và 5 → ArgumentError', () {
      final card = service.newCard(cardId: 1);
      expect(() => service.review(card, 0, t0), throwsArgumentError);
      expect(() => service.review(card, 5, t0), throwsArgumentError);
    });

    test('rating 1–4 đều hợp lệ', () {
      for (final rating in [1, 2, 3, 4]) {
        final r = service.review(service.newCard(cardId: rating), rating, t0);
        expect(r.reviewLog.rating.value, rating);
      }
    });

    test('now giờ địa phương được chuẩn hóa về UTC', () {
      final result = service.review(
        service.newCard(cardId: 1),
        3,
        DateTime(2026, 11, 19, 8),
      );
      expect(result.card.lastReview!.isUtc, isTrue);
      expect(result.card.lastReview, DateTime(2026, 11, 19, 8).toUtc());
    });
  });

  group('FsrsService.retrievability', () {
    final service = FsrsService();

    test('chưa ôn tập (lastReview null) → 0', () {
      final card = service.newCard(cardId: 1);
      expect(service.retrievability(card, t0), 0);
    });

    test('giảm theo thời gian', () {
      var card = service.review(service.newCard(cardId: 1), 3, t0).card;
      final rNow = service.retrievability(card, t0);
      final rLater = service.retrievability(
        card,
        t0.add(const Duration(days: 10)),
      );
      expect(rNow, 1.0);
      expect(rLater, lessThan(rNow));
    });

    test('retrievability với now địa phương được chuẩn hóa UTC', () {
      final card = service.review(service.newCard(cardId: 1), 3, t0).card;
      final localNow = DateTime(2026, 11, 29, 8);
      expect(
        service.retrievability(card, localNow),
        service.retrievability(card, localNow.toUtc()),
      );
    });
  });

  group('Không phụ thuộc cứng cấu hình (README: Scheduler mặc định)', () {
    final service = FsrsService(
      scheduler: fsrs.Scheduler(enableFuzzing: false),
    );

    test('thẻ mới + Good → đến hạn đúng 10 phút', () {
      final r = service.review(service.newCard(cardId: 1), 3, t0);
      expect(r.card.state, fsrs.State.learning);
      expect(r.card.step, 1);
      expect(r.card.due, t0.add(const Duration(minutes: 10)));
    });

    test('thẻ mới + Again → đến hạn đúng 1 phút', () {
      final r = service.review(service.newCard(cardId: 1), 1, t0);
      expect(r.card.due, t0.add(const Duration(minutes: 1)));
    });
  });

  group('Cấu hình production (steps rỗng)', () {
    final service = FsrsService(); // learningSteps/relearningSteps rỗng

    test('Again ≤ Hard ≤ Good ≤ Easy (so sánh không ngặt)', () {
      Duration gap(int rating) => service
          .review(service.newCard(cardId: rating), rating, t0)
          .card
          .due
          .difference(t0);
      final gaps = [for (var r = 1; r <= 4; r++) gap(r)];
      expect(gaps[0] <= gaps[1], isTrue, reason: 'gaps=$gaps');
      expect(gaps[1] <= gaps[2], isTrue, reason: 'gaps=$gaps');
      expect(gaps[2] <= gaps[3], isTrue, reason: 'gaps=$gaps');
      expect(gaps[3], greaterThan(Duration.zero));
    });

    test('thẻ mới + mọi rating → thẳng sang Review, step null', () {
      for (final rating in [1, 2, 3, 4]) {
        final r = service.review(service.newCard(cardId: rating), rating, t0);
        expect(r.card.state, fsrs.State.review, reason: 'rating=$rating');
        expect(r.card.step, isNull);
      }
    });

    test('Again ở Review KHÔNG vào Relearning', () {
      var card = service.review(service.newCard(cardId: 1), 3, t0).card;
      card = service.review(card, 1, card.due).card;
      expect(card.state, fsrs.State.review);
      expect(card.step, isNull);
    });
  });

  group('nextReviewDate sau lastReviewDate + Again giảm stability', () {
    test('nextReviewDate luôn sau lastReviewDate', () {
      final service = FsrsService();
      for (final rating in [1, 2, 3, 4]) {
        final r = service.review(service.newCard(cardId: rating), rating, t0);
        expect(
          r.card.due.isAfter(r.card.lastReview!),
          isTrue,
          reason: 'rating=$rating',
        );
      }
    });

    test('Again làm giảm stability (thẻ review)', () {
      final service = FsrsService();
      var card = service.review(service.newCard(cardId: 1), 3, t0).card;
      final before = card.stability!;
      final again = service.review(card, 1, card.due).card;
      expect(again.stability!, lessThan(before));
    });
  });

  group('FsrsService.stableCardId', () {
    test('deterministic và khác nhau cho chuỗi khác nhau', () {
      expect(
        FsrsService.stableCardId('hello'),
        FsrsService.stableCardId('hello'),
      );
      expect(
        FsrsService.stableCardId('a'),
        isNot(FsrsService.stableCardId('b')),
      );
      expect(FsrsService.stableCardId('x'), greaterThan(0));
    });
  });

  group('FsrsService.review — không đổi thẻ gốc (copyWith)', () {
    test('thẻ gốc giữ nguyên sau khi review trả về thẻ mới', () {
      final service = FsrsService();
      var card = service.review(service.newCard(cardId: 1), 3, t0).card;
      final before = (
        state: card.state,
        step: card.step,
        stability: card.stability,
        difficulty: card.difficulty,
        due: card.due,
        lastReview: card.lastReview,
      );
      final result = service.review(card, 1, card.due);
      expect(result.card, isNot(equals(card)));
      expect(card.state, before.state);
      expect(card.step, before.step);
      expect(card.stability, before.stability);
      expect(card.difficulty, before.difficulty);
      expect(card.due, before.due);
      expect(card.lastReview, before.lastReview);
    });
  });
}
