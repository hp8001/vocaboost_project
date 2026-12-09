import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/learning_constants.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress_status.dart';

WordProgress _progress({
  required String state,
  required double stability,
  int totalReviews = 3,
  DateTime? nextReviewDate,
}) =>
    WordProgress(
      wordId: 'w1',
      topicId: 'family',
      stability: stability,
      difficulty: 5.0,
      nextReviewDate: nextReviewDate ?? DateTime.utc(2026, 11, 30),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: totalReviews,
      correctReviews: totalReviews,
      state: state,
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

void main() {
  group('WordProgressClassifier.classify', () {
    test('null → Mới (chưa có tài liệu tiến độ)', () {
      expect(
        WordProgressClassifier.classify(null),
        WordProgressStatus.newWord,
      );
      expect(WordProgressStatus.newWord.label, 'Mới');
    });

    test('state learning/relearning → Đang học', () {
      expect(
        WordProgressClassifier.classify(
          _progress(state: 'learning', stability: 0.5),
        ),
        WordProgressStatus.learning,
      );
      expect(
        WordProgressClassifier.classify(
          _progress(state: 'relearning', stability: 1),
        ),
        WordProgressStatus.learning,
      );
      expect(WordProgressStatus.learning.label, 'Đang học');
    });

    test('review + stability < ngưỡng → Ôn lại', () {
      expect(
        WordProgressClassifier.classify(
          _progress(
            state: 'review',
            stability: LearningConstants.masteredStabilityDays - 0.01,
          ),
        ),
        WordProgressStatus.review,
      );
      expect(WordProgressStatus.review.label, 'Ôn lại');
    });

    test('review + stability ≥ ngưỡng nhưng totalReviews < masteredMinReviews → Ôn lại', () {
      expect(
        WordProgressClassifier.classify(
          _progress(
            state: 'review',
            stability: 16,
            totalReviews: LearningConstants.masteredMinReviews - 1,
          ),
        ),
        WordProgressStatus.review,
      );
    });

    test('review + stability ≥ ngưỡng + totalReviews ≥ masteredMinReviews → Thuần thục', () {
      expect(
        WordProgressClassifier.classify(
          _progress(
            state: 'review',
            stability: LearningConstants.masteredStabilityDays,
            totalReviews: LearningConstants.masteredMinReviews,
          ),
        ),
        WordProgressStatus.mastered,
      );
      expect(WordProgressStatus.mastered.label, 'Thuần thục');
    });

    test('hằng số ngưỡng mặc định: masteredStabilityDays = 7.0, masteredMinReviews = 2', () {
      expect(LearningConstants.masteredStabilityDays, 7.0);
      expect(LearningConstants.masteredMinReviews, 2);
    });
  });

  group('isDue — đến hạn ôn tập (P10-2b)', () {
    test('null → false (chưa có tiến độ)', () {
      expect(isDue(null, DateTime.utc(2026, 11, 20)), isFalse);
    });

    test('nextReviewDate bằng now → true (đúng hạn)', () {
      final now = DateTime.utc(2026, 11, 20, 8, 0);
      expect(
        isDue(
          _progress(
            state: 'review',
            stability: 3,
            nextReviewDate: now,
          ),
          now,
        ),
        isTrue,
      );
    });

    test('nextReviewDate trước now → true (quá hạn)', () {
      expect(
        isDue(
          _progress(
            state: 'review',
            stability: 3,
            nextReviewDate: DateTime.utc(2026, 11, 10),
          ),
          DateTime.utc(2026, 11, 20),
        ),
        isTrue,
      );
    });

    test('nextReviewDate sau now → false (chưa đến hạn)', () {
      expect(
        isDue(
          _progress(
            state: 'review',
            stability: 3,
            nextReviewDate: DateTime.utc(2026, 11, 30),
          ),
          DateTime.utc(2026, 11, 20),
        ),
        isFalse,
      );
    });
  });
}
