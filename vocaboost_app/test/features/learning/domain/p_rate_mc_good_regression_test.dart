import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/quiz_constants.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress_mapper.dart';

/// P-RATE — Test hồi quy cho đúng lỗi đã gây ra quyết định P2 (entry 38):
/// với P2 (mọi câu đúng → Good(3)), một từ luôn trả lời đúng bằng Trắc nghiệm
/// qua 10 lần ôn đúng hạn phải KHÔNG bao giờ bị gắn isWeak và difficulty KHÔNG
/// được tăng (chính sách cũ Hard(2) làm difficulty leo 9.05 và gắn isWeak sai
/// từ lần ôn thứ 3).
///
/// Dùng FsrsService + WordProgressMapper THẬT; fuzzing đã tắt qua
/// FsrsConstants.enableFuzzing=false (P6A (b)) → kết quả xác định.
void main() {
  test(
    'MC đúng liên tiếp 10 lần (rating 3 tại nextReviewDate): isWeakFor luôn '
    'false, difficulty không tăng',
    () {
      // Neo chính sách P2: MC đúng → Good(3) (đổi từ Hard(2) sau P-RATE).
      expect(QuizConstants.mcCorrectRating, 3);

      // Lần học đầu (Flashcard): từ mới → Good(3).
      var progress = WordProgressMapper.applyReview(
        null,
        wordId: 'sim_word_p2',
        topicId: 'family',
        rating: 3,
        now: DateTime.utc(2026, 11, 1, 8, 0),
      );

      var previousDifficulty = progress.difficulty;
      final stepLog = <String>[];

      // Bước 0 (lần học đầu): totalReviews = 1 → không bao giờ isWeak.
      expect(
        WordProgressMapper.isWeakFor(progress.difficulty, progress.totalReviews),
        isFalse,
        reason: 'bước 0 (lần học đầu): difficulty=${progress.difficulty}, '
            'totalReviews=${progress.totalReviews}',
      );

      for (var i = 1; i <= 10; i++) {
        // Ôn đúng hạn tại nextReviewDate — MC đúng → rating 3 (P2).
        progress = WordProgressMapper.applyReview(
          progress,
          wordId: progress.wordId,
          topicId: progress.topicId,
          rating: 3,
          now: progress.nextReviewDate,
        );

        final intervalDays =
            progress.nextReviewDate.difference(progress.lastReviewDate!).inDays;

        stepLog.add('bước $i: difficulty=${progress.difficulty}, '
            'stability=${progress.stability}, interval=$intervalDays ngày, '
            'totalReviews=${progress.totalReviews}');

        expect(
          WordProgressMapper.isWeakFor(progress.difficulty, progress.totalReviews),
          isFalse,
          reason: 'bước $i: difficulty=${progress.difficulty}, '
              'stability=${progress.stability}, interval=$intervalDays ngày, '
              'totalReviews=${progress.totalReviews}',
        );
        expect(
          progress.difficulty,
          lessThanOrEqualTo(previousDifficulty),
          reason: 'bước $i: difficulty $previousDifficulty -> '
              '${progress.difficulty} (phải không tăng)',
        );
        previousDifficulty = progress.difficulty;
      }

      // Nêu số liệu từng bước để báo cáo (không ảnh hưởng khẳng định).
      for (final line in stepLog) {
        // ignore: avoid_print
        print('[P-RATE regression] $line');
      }
      // Nêu số liệu bước cuối để báo cáo.
      // ignore: avoid_print
      print('[P-RATE regression] difficulty cuối=${progress.difficulty}, '
          'stability=${progress.stability}, totalReviews=${progress.totalReviews}, '
          'state=${progress.state}, interval cuối='
          '${progress.nextReviewDate.difference(progress.lastReviewDate!).inDays} ngày');
    },
  );
}
