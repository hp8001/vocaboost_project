import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;

import 'package:vocaboost_app/features/learning/domain/fsrs_service.dart';

/// Kiểm chứng bắt buộc P7b-1: đọc mã nguồn gói fsrs 2.0.1 và minh họa hành
/// vi THỰC TẾ khi ôn một thẻ ở trạng thái Review với thời gian kể từ lần ôn
/// trước < 1 ngày (kể cả cùng ngày). Chỉ kiểm tra hành vi quan sát được qua
/// API của gói — KHÔNG cài lại công thức trong test.
void main() {
  group('FsrsService — ôn thẻ Review < 1 ngày (hành vi quan sát được)', () {
    final service = FsrsService();
    final firstReviewAt = DateTime.utc(2026, 11, 20, 8, 0);

    fsrs.Card reviewCard({double stability = 5.0}) => fsrs.Card(
          cardId: 1,
          state: fsrs.State.review,
          step: null,
          stability: stability,
          difficulty: 5.0,
          due: firstReviewAt.add(const Duration(days: 5)),
          lastReview: firstReviewAt,
        );

    test('cùng ngày (2h sau): giữ Review, interval ≥ 1 ngày, lastReview cập nhật',
        () {
      final now = firstReviewAt.add(const Duration(hours: 2));
      final result = service.review(reviewCard(), 3, now);

      expect(result.card.state, fsrs.State.review);
      expect(result.card.step, isNull);
      expect(result.card.lastReview, now.toUtc());
      // Khoảng ôn luôn tính theo ngày nguyên, tối thiểu 1 ngày.
      expect(result.card.due.difference(now).inDays, greaterThanOrEqualTo(1));
    });

    test('cùng ngày Again: giữ Review (relearningSteps rỗng), interval ≥ 1 ngày',
        () {
      final now = firstReviewAt.add(const Duration(hours: 2));
      final result = service.review(reviewCard(), 1, now);

      expect(result.card.state, fsrs.State.review);
      expect(result.card.due.difference(now).inDays, greaterThanOrEqualTo(1));
    });

    test('cùng ngày: Hard cho stability nhỏ hơn Good (cùng thẻ xuất phát)', () {
      final now = firstReviewAt.add(const Duration(hours: 2));
      final hard = service.review(reviewCard(), 2, now).card;
      final good = service.review(reviewCard(), 3, now).card;

      expect(hard.stability, lessThan(good.stability!));
    });

    test(
        'mốc 25 giờ (≥ 1 ngày): vẫn ôn bình thường, giữ Review, interval ≥ 1 ngày',
        () {
      final now = firstReviewAt.add(const Duration(hours: 25));
      final result = service.review(reviewCard(), 3, now);

      expect(result.card.state, fsrs.State.review);
      expect(result.card.lastReview, now.toUtc());
      expect(result.card.due.difference(now).inDays, greaterThanOrEqualTo(1));

      // Nhánh dài hạn (≥ 1 ngày) cho kết quả khác nhánh ngắn hạn (< 1 ngày)
      // với cùng thẻ xuất phát và cùng rating.
      final sameDay = service
          .review(reviewCard(), 3, firstReviewAt.add(const Duration(hours: 2)))
          .card;
      expect(result.card.stability, isNot(closeTo(sameDay.stability!, 1e-9)));
    });
  });
}
