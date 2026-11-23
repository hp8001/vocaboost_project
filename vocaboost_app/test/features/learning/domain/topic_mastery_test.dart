import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/topic_mastery.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

WordProgress _progress({
  required String wordId,
  required String state,
  required double stability,
  int totalReviews = 3,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: stability,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 11, 30),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: totalReviews,
      correctReviews: totalReviews,
      state: state,
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

Vocabulary _vocab(String id, String topicId) => Vocabulary(
      id: id,
      word: 'w-$id',
      meaning: 'nghĩa',
      ipa: '/wɔːd/',
      exampleEn: 'example',
      exampleVi: 'ví dụ',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: true,
    );

void main() {
  group('countMasteredByTopic', () {
    test('nhiều chủ đề — chỉ đếm từ Thuần thục', () {
      final progress = [
        _progress(wordId: 'w1', state: 'review', stability: 16),
        _progress(wordId: 'w2', state: 'review', stability: 3),
        _progress(wordId: 'w3', state: 'review', stability: 16),
        _progress(wordId: 'w5', state: 'review', stability: 16),
      ];
      final active = [
        _vocab('w1', 'family'),
        _vocab('w2', 'family'),
        _vocab('w3', 'travel'),
        _vocab('w4', 'travel'),
      ];
      final result = TopicMastery.countMasteredByTopic(
        progress: progress,
        activeVocabularies: active,
      );
      expect(result, {'family': 1, 'travel': 1});
    });

    test('bỏ mồ côi (tiến độ của từ không nằm trong active)', () {
      final progress = [
        _progress(wordId: 'ghost', state: 'review', stability: 16),
      ];
      final active = [_vocab('w1', 'family')];
      final result = TopicMastery.countMasteredByTopic(
        progress: progress,
        activeVocabularies: active,
      );
      expect(result, isEmpty);
    });

    test('từ active không có tiến độ không được tính', () {
      final progress = [
        _progress(wordId: 'w1', state: 'review', stability: 16),
      ];
      final active = [
        _vocab('w1', 'family'),
        _vocab('w2', 'family'),
      ];
      final result = TopicMastery.countMasteredByTopic(
        progress: progress,
        activeVocabularies: active,
      );
      expect(result, {'family': 1});
    });

    test('biên: 6.99 → không đếm; 7.0 + totalReviews 1 → không đếm; 7.0 + totalReviews 2 → đếm', () {
      final progress = [
        _progress(wordId: 'w1', state: 'review', stability: 6.99, totalReviews: 3),
        _progress(wordId: 'w2', state: 'review', stability: 7.0, totalReviews: 1),
        _progress(wordId: 'w3', state: 'review', stability: 7.0, totalReviews: 2),
      ];
      final active = [
        _vocab('w1', 'family'),
        _vocab('w2', 'family'),
        _vocab('w3', 'family'),
      ];
      final result = TopicMastery.countMasteredByTopic(
        progress: progress,
        activeVocabularies: active,
      );
      expect(result, {'family': 1});
    });
  });

  group('masteryPercent', () {
    test('total 0 → 0', () {
      expect(TopicMastery.masteryPercent(mastered: 0, total: 0), 0);
      expect(TopicMastery.masteryPercent(mastered: 5, total: 0), 0);
    });

    test('1/10 → 10; 1/3 → 33; 2/3 → 67', () {
      expect(TopicMastery.masteryPercent(mastered: 1, total: 10), 10);
      expect(TopicMastery.masteryPercent(mastered: 1, total: 3), 33);
      expect(TopicMastery.masteryPercent(mastered: 2, total: 3), 67);
    });

    test('mastered > total bị cắt về 100', () {
      expect(TopicMastery.masteryPercent(mastered: 15, total: 10), 100);
      expect(TopicMastery.masteryPercent(mastered: 10, total: 10), 100);
    });
  });
}
