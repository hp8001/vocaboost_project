import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/statistics/domain/study_target_progress.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

WordProgress _progress(String wordId, String topicId) => WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3,
      difficulty: 5,
      nextReviewDate: DateTime.utc(2026, 12, 1),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: 1,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

Topic _topic(String id) => Topic(
      id: id,
      nameVi: 'Gia đình',
      nameEn: 'Family',
      icon: '👨‍👩‍👧‍👦',
      totalWords: 2,
      order: 1,
      isActive: true,
    );

Vocabulary _vocab(String id, String topicId, {bool isActive = true}) => Vocabulary(
      id: id,
      word: 'mother',
      meaning: 'mẹ',
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: isActive,
    );

void main() {
  group('computeStudyTargetProgress', () {
    test('đếm từ active thuộc chủ đề active', () {
      final result = computeStudyTargetProgress(
        progress: [_progress('w1', 'family'), _progress('w2', 'travel')],
        activeVocabs: [_vocab('w1', 'family'), _vocab('w2', 'travel')],
        activeTopics: [_topic('family'), _topic('travel')],
      );
      expect(result.targetWords, 2);
      expect(result.learnedWords, 2);
    });

    test('từ ẩn (isActive=false) không tính', () {
      final result = computeStudyTargetProgress(
        progress: [_progress('w1', 'family'), _progress('wHidden', 'family')],
        activeVocabs: [
          _vocab('w1', 'family'),
          _vocab('wHidden', 'family', isActive: false),
        ],
        activeTopics: [_topic('family')],
      );
      expect(result.targetWords, 1);
      expect(result.learnedWords, 1);
    });

    test('chủ đề ẩn không tính', () {
      final result = computeStudyTargetProgress(
        progress: [_progress('w1', 'family'), _progress('w2', 'hidden')],
        activeVocabs: [_vocab('w1', 'family'), _vocab('w2', 'hidden')],
        activeTopics: [_topic('family')],
      );
      expect(result.targetWords, 1);
      expect(result.learnedWords, 1);
    });

    test('từ active thuộc chủ đề bị ẩn bị loại', () {
      final result = computeStudyTargetProgress(
        progress: [_progress('w2', 'hidden')],
        activeVocabs: [_vocab('w2', 'hidden')],
        activeTopics: [_topic('family')],
      );
      expect(result.targetWords, 0);
      expect(result.learnedWords, 0);
    });

    test('tiến độ mồ côi (từ đã ẩn/xóa) không tính', () {
      final result = computeStudyTargetProgress(
        progress: [_progress('ghost', 'family')],
        activeVocabs: [_vocab('w1', 'family')],
        activeTopics: [_topic('family')],
      );
      expect(result.targetWords, 1);
      expect(result.learnedWords, 0);
    });

    test('learned ≤ target khi có mồ côi', () {
      final result = computeStudyTargetProgress(
        progress: [_progress('w1', 'family'), _progress('ghost', 'family')],
        activeVocabs: [_vocab('w1', 'family'), _vocab('w2', 'family')],
        activeTopics: [_topic('family')],
      );
      expect(result.targetWords, 2);
      expect(result.learnedWords, 1);
      expect(result.learnedWords <= result.targetWords, isTrue);
    });
  });
}
