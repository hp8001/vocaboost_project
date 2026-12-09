import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/statistics/domain/topic_accuracy.dart';

WordProgress _progress({
  required String wordId,
  required String topicId,
  required int totalReviews,
  required int correctReviews,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3,
      difficulty: 5,
      nextReviewDate: DateTime.utc(2026, 11, 20, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 19, 8, 0),
      totalReviews: totalReviews,
      correctReviews: correctReviews,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80,
      isWeak: false,
    );

void main() {
  group('TopicAccuracyEngine.accuracyByTopic', () {
    test('gộp tổng correct/total của nhiều từ, không trung bình từng từ', () {
      final result = TopicAccuracyEngine.accuracyByTopic(
        progress: [
          _progress(wordId: 'w1', topicId: 'a', totalReviews: 5, correctReviews: 2),
          _progress(wordId: 'w2', topicId: 'a', totalReviews: 1, correctReviews: 0),
        ],
        activeTopicIds: {'a'},
      );
      expect(result, hasLength(1));
      expect(result.single.topicId, 'a');
      expect(result.single.correctRate, closeTo(2 / 6, 1e-9));
      expect(result.single.totalReviews, 6);
    });

    test('loại chủ đề không active (kể cả có lượt ôn)', () {
      final result = TopicAccuracyEngine.accuracyByTopic(
        progress: [
          _progress(wordId: 'w1', topicId: 'hidden', totalReviews: 10, correctReviews: 1),
          _progress(wordId: 'w2', topicId: 'visible', totalReviews: 10, correctReviews: 9),
        ],
        activeTopicIds: {'visible'},
      );
      expect(result.map((e) => e.topicId).toList(), ['visible']);
    });

    test('loại chủ đề có tổng totalReviews < 1', () {
      final result = TopicAccuracyEngine.accuracyByTopic(
        progress: [
          _progress(wordId: 'w1', topicId: 'a', totalReviews: 0, correctReviews: 0),
          _progress(wordId: 'w2', topicId: 'b', totalReviews: 1, correctReviews: 1),
        ],
        activeTopicIds: {'a', 'b'},
      );
      expect(result.map((e) => e.topicId).toList(), ['b']);
    });

    test('sắp xếp ổn định theo topicId bất kể thứ tự đầu vào', () {
      final result = TopicAccuracyEngine.accuracyByTopic(
        progress: [
          _progress(wordId: 'w1', topicId: 'zeta', totalReviews: 2, correctReviews: 1),
          _progress(wordId: 'w2', topicId: 'alpha', totalReviews: 2, correctReviews: 1),
          _progress(wordId: 'w3', topicId: 'beta', totalReviews: 2, correctReviews: 1),
        ],
        activeTopicIds: {'alpha', 'zeta', 'beta'},
      );
      expect(result.map((e) => e.topicId).toList(), ['alpha', 'beta', 'zeta']);
    });

    test('nhiều chủ đề: trả đủ topicId/correctRate/totalReviews', () {
      final result = TopicAccuracyEngine.accuracyByTopic(
        progress: [
          _progress(wordId: 'w1', topicId: 'good', totalReviews: 10, correctReviews: 9),
          _progress(wordId: 'w2', topicId: 'weak', totalReviews: 4, correctReviews: 1),
        ],
        activeTopicIds: {'good', 'weak'},
      );
      expect(result, hasLength(2));
      final byId = {for (final e in result) e.topicId: e};
      expect(byId['good']!.correctRate, closeTo(0.9, 1e-9));
      expect(byId['good']!.totalReviews, 10);
      expect(byId['weak']!.correctRate, closeTo(0.25, 1e-9));
      expect(byId['weak']!.totalReviews, 4);
    });

    test('rỗng → danh sách rỗng', () {
      expect(
        TopicAccuracyEngine.accuracyByTopic(progress: const [], activeTopicIds: {'a'}),
        isEmpty,
      );
    });
  });
}
