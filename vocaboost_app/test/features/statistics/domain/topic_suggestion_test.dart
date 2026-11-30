import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/statistics/domain/topic_suggestion.dart';

WordProgress _progress({
  required String wordId,
  required String topicId,
  required int totalReviews,
  required int correctReviews,
  DateTime? nextReviewDate,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3,
      difficulty: 5,
      nextReviewDate: nextReviewDate ?? DateTime.utc(2026, 11, 20, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 19, 8, 0),
      totalReviews: totalReviews,
      correctReviews: correctReviews,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80,
      isWeak: false,
    );

final _now = DateTime.utc(2026, 11, 20, 8, 0);

void main() {
  group('TopicSuggestionEngine.suggest', () {
    test('gộp tổng correct/total của nhiều từ, không trung bình từng từ', () {
      final result = TopicSuggestionEngine.suggest(
        progress: [
          _progress(wordId: 'w1', topicId: 'a', totalReviews: 5, correctReviews: 2),
          _progress(wordId: 'w2', topicId: 'a', totalReviews: 1, correctReviews: 0),
        ],
        activeTopicIds: {'a'},
        now: _now,
      );
      expect(result, hasLength(1));
      expect(result.single.correctRate, closeTo(2 / 6, 1e-9));
    });

    test('sắp xếp theo tỷ lệ đúng tăng dần', () {
      final result = TopicSuggestionEngine.suggest(
        progress: [
          _progress(wordId: 'w1', topicId: 'good', totalReviews: 10, correctReviews: 9),
          _progress(wordId: 'w2', topicId: 'weak', totalReviews: 4, correctReviews: 1),
        ],
        activeTopicIds: {'good', 'weak'},
        now: _now,
      );
      expect(result.map((e) => e.topicId).toList(), ['weak', 'good']);
    });

    test('hòa tỷ lệ → nhiều từ đến hạn hơn xếp trước', () {
      final result = TopicSuggestionEngine.suggest(
        progress: [
          // a: 1 từ đến hạn; b: 3 từ đến hạn; cùng tỷ lệ 0.5.
          _progress(
            wordId: 'w1',
            topicId: 'a',
            totalReviews: 4,
            correctReviews: 2,
            nextReviewDate: DateTime.utc(2026, 11, 19),
          ),
          _progress(
            wordId: 'w2',
            topicId: 'a',
            totalReviews: 4,
            correctReviews: 2,
            nextReviewDate: DateTime.utc(2026, 12, 1),
          ),
          _progress(
            wordId: 'w3',
            topicId: 'b',
            totalReviews: 4,
            correctReviews: 2,
            nextReviewDate: DateTime.utc(2026, 11, 19),
          ),
          _progress(
            wordId: 'w4',
            topicId: 'b',
            totalReviews: 4,
            correctReviews: 2,
            nextReviewDate: DateTime.utc(2026, 11, 19),
          ),
          _progress(
            wordId: 'w5',
            topicId: 'b',
            totalReviews: 4,
            correctReviews: 2,
            nextReviewDate: DateTime.utc(2026, 11, 19),
          ),
        ],
        activeTopicIds: {'a', 'b'},
        now: _now,
      );
      expect(result.first.topicId, 'b');
    });

    test('hòa tỷ lệ + số đến hạn → theo topicId để ổn định', () {
      final result = TopicSuggestionEngine.suggest(
        progress: [
          _progress(
            wordId: 'w1',
            topicId: 'beta',
            totalReviews: 4,
            correctReviews: 2,
            nextReviewDate: DateTime.utc(2026, 11, 19),
          ),
          _progress(
            wordId: 'w2',
            topicId: 'alpha',
            totalReviews: 4,
            correctReviews: 2,
            nextReviewDate: DateTime.utc(2026, 11, 19),
          ),
        ],
        activeTopicIds: {'alpha', 'beta'},
        now: _now,
      );
      expect(result.map((e) => e.topicId).toList(), ['alpha', 'beta']);
    });

    test('loại chủ đề có tổng totalReviews < 1', () {
      final result = TopicSuggestionEngine.suggest(
        progress: [
          _progress(wordId: 'w1', topicId: 'a', totalReviews: 0, correctReviews: 0),
          _progress(wordId: 'w2', topicId: 'b', totalReviews: 1, correctReviews: 1),
        ],
        activeTopicIds: {'a', 'b'},
        now: _now,
      );
      expect(result.map((e) => e.topicId).toList(), ['b']);
    });

    test('loại chủ đề không active (kể cả có lượt ôn)', () {
      final result = TopicSuggestionEngine.suggest(
        progress: [
          _progress(wordId: 'w1', topicId: 'hidden', totalReviews: 10, correctReviews: 1),
          _progress(wordId: 'w2', topicId: 'visible', totalReviews: 10, correctReviews: 9),
        ],
        activeTopicIds: {'visible'},
        now: _now,
      );
      expect(result.map((e) => e.topicId).toList(), ['visible']);
    });

    test('trả tối đa 2', () {
      final result = TopicSuggestionEngine.suggest(
        progress: [
          for (var i = 0; i < 4; i++)
            _progress(wordId: 'w$i', topicId: 't$i', totalReviews: 4, correctReviews: i),
        ],
        activeTopicIds: {'t0', 't1', 't2', 't3'},
        now: _now,
      );
      expect(result, hasLength(2));
      expect(result.map((e) => e.topicId).toList(), ['t0', 't1']);
    });

    test('ít hơn 2 → trả số có được', () {
      final result = TopicSuggestionEngine.suggest(
        progress: [
          _progress(wordId: 'w1', topicId: 'a', totalReviews: 2, correctReviews: 1),
        ],
        activeTopicIds: {'a'},
        now: _now,
      );
      expect(result, hasLength(1));
      expect(result.single.topicId, 'a');
    });

    test('rỗng → danh sách rỗng', () {
      expect(
        TopicSuggestionEngine.suggest(
          progress: const [],
          activeTopicIds: {'a'},
          now: _now,
        ),
        isEmpty,
      );
    });
  });
}
