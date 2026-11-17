import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';

void main() {
  final nextReview = DateTime.utc(2026, 11, 20);
  final lastReview = DateTime.utc(2026, 11, 18);

  WordProgress buildProgress() => WordProgress(
        wordId: 'w1',
        topicId: 'family',
        stability: 2.5,
        difficulty: 6.4,
        nextReviewDate: nextReview,
        lastReviewDate: lastReview,
        totalReviews: 4,
        correctReviews: 3,
        state: 'review',
        lastRating: 3,
        pronunciationBestScore: 85.5,
        isWeak: false,
        lastPronunciationConfidence: 0.87,
      );

  Map<String, dynamic> progressMap({
    bool includeLastReview = true,
    bool includeConfidence = true,
  }) =>
      <String, dynamic>{
        'wordId': 'w1',
        'topicId': 'family',
        'stability': 2.5,
        'difficulty': 6.4,
        'nextReviewDate': nextReview,
        if (includeLastReview) 'lastReviewDate': lastReview,
        'totalReviews': 4,
        'correctReviews': 3,
        'state': 'review',
        'lastRating': 3,
        'pronunciationBestScore': 85.5,
        'isWeak': false,
        if (includeConfidence) 'lastPronunciationConfidence': 0.87,
      };

  group('WordProgress', () {
    test('round-trip toMap → fromMap giữ nguyên instance', () {
      final progress = buildProgress();
      expect(WordProgress.fromMap(progress.toMap()), progress);
    });

    test('field double đọc được từ int (Firestore) và round-trip ổn định', () {
      final map = progressMap()
        ..['stability'] = 2
        ..['difficulty'] = 6
        ..['pronunciationBestScore'] = 85;
      final progress = WordProgress.fromMap(map);
      expect(progress.stability, 2.0);
      expect(progress.difficulty, 6.0);
      expect(progress.pronunciationBestScore, 85.0);
      final out = progress.toMap();
      expect(out['stability'], 2.0);
      expect(out['difficulty'], 6.0);
      expect(out['pronunciationBestScore'], 85.0);
      expect(WordProgress.fromMap(out), progress);
    });

    test('lastReviewDate và lastPronunciationConfidence là nullable', () {
      final progress = WordProgress.fromMap(
        progressMap(includeLastReview: false, includeConfidence: false),
      );
      expect(progress.lastReviewDate, isNull);
      expect(progress.lastPronunciationConfidence, isNull);
      expect(progress.toMap()['lastReviewDate'], isNull);
      expect(progress.toMap()['lastPronunciationConfidence'], isNull);
      expect(WordProgress.fromMap(progress.toMap()), progress);
    });

    test('chuyển DateTime có offset về UTC', () {
      final map = progressMap()
        ..['nextReviewDate'] = DateTime.parse('2026-11-20T13:00:00+07:00')
        ..['lastReviewDate'] = DateTime.parse('2026-11-18T03:00:00+07:00');
      final progress = WordProgress.fromMap(map);
      expect(progress.nextReviewDate, DateTime.utc(2026, 11, 20, 6, 0));
      expect(progress.lastReviewDate, DateTime.utc(2026, 11, 17, 20, 0));
      expect(progress.nextReviewDate.isUtc, isTrue);
      expect(progress.lastReviewDate!.isUtc, isTrue);
    });

    test('thiếu field bắt buộc ném FormatException', () {
      expect(
        () => WordProgress.fromMap({...progressMap()..remove('state')}),
        throwsFormatException,
      );
    });
  });
}
