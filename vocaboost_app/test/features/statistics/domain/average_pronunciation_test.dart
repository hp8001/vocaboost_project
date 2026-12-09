import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/statistics/domain/average_pronunciation.dart';

WordProgress _progress({required String wordId, required double score}) =>
    WordProgress(
      wordId: wordId,
      topicId: 't',
      stability: 3,
      difficulty: 5,
      nextReviewDate: DateTime.utc(2026, 11, 20, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 19, 8, 0),
      totalReviews: 2,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: score,
      isWeak: false,
    );

void main() {
  group('AveragePronunciation.average', () {
    test('trung bình điểm tốt nhất của các từ có điểm > 0', () {
      final r = AveragePronunciation.average(
        progress: [
          _progress(wordId: 'w1', score: 80),
          _progress(wordId: 'w2', score: 90),
        ],
      );
      expect(r.averageBestScore, 85.0);
      expect(r.practicedWordsCount, 2);
    });

    test('loại từ chưa luyện (điểm 0)', () {
      final r = AveragePronunciation.average(
        progress: [
          _progress(wordId: 'w1', score: 0),
          _progress(wordId: 'w2', score: 80),
          _progress(wordId: 'w3', score: 100),
        ],
      );
      expect(r.averageBestScore, 90.0);
      expect(r.practicedWordsCount, 2);
    });

    test('làm tròn 1 chữ số', () {
      final r = AveragePronunciation.average(
        progress: [
          _progress(wordId: 'w1', score: 83.3333),
          _progress(wordId: 'w2', score: 66.6666),
        ],
      );
      // (83.3333 + 66.6666) / 2 = 74.99995 → 75.0
      expect(r.averageBestScore, 75.0);
      final r2 = AveragePronunciation.average(
        progress: [_progress(wordId: 'w1', score: 83.3333)],
      );
      expect(r2.averageBestScore, 83.3);
    });

    test('một từ duy nhất', () {
      final r = AveragePronunciation.average(
        progress: [_progress(wordId: 'w1', score: 42.42)],
      );
      expect(r.averageBestScore, 42.4);
      expect(r.practicedWordsCount, 1);
    });

    test('không có từ nào → null và 0', () {
      final r = AveragePronunciation.average(progress: const []);
      expect(r.averageBestScore, isNull);
      expect(r.practicedWordsCount, 0);
    });

    test('tất cả điểm 0 → null và 0', () {
      final r = AveragePronunciation.average(
        progress: [
          _progress(wordId: 'w1', score: 0),
          _progress(wordId: 'w2', score: 0),
        ],
      );
      expect(r.averageBestScore, isNull);
      expect(r.practicedWordsCount, 0);
    });
  });
}
