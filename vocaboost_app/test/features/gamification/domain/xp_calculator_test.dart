import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/gamification_constants.dart';
import 'package:vocaboost_app/features/gamification/domain/xp_calculator.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';

SessionSummary makeSummary({
  SessionType sessionType = SessionType.learn,
  int wordsStudied = 10,
  int correctCount = 0,
  int incorrectCount = 0,
  int dueCorrectCount = 0,
  Map<int, int> ratingCounts = const {},
  int pronunciationXp = 0,
}) =>
    SessionSummary(
      startedAt: DateTime.utc(2026, 11, 27, 8),
      finishedAt: DateTime.utc(2026, 11, 27, 8, 5),
      wordsStudied: wordsStudied,
      correctCount: correctCount,
      incorrectCount: incorrectCount,
      dueCorrectCount: dueCorrectCount,
      ratingCounts: ratingCounts,
      sessionType: sessionType,
      pronunciationXp: pronunciationXp,
    );

void main() {
  const calculator = XpCalculator();

  group('XpCalculator.learn', () {
    test('+10 mỗi từ, bất kể rating', () {
      expect(calculator.xpForSession(makeSummary(wordsStudied: 1)), 10);
      expect(calculator.xpForSession(makeSummary()), 100);
      expect(
        calculator.xpForSession(makeSummary(
          wordsStudied: 10,
          ratingCounts: const {1: 10},
        )),
        100,
      );
    });
  });

  group('XpCalculator.review (bảng XP)', () {
    test('Again=1', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.review,
          ratingCounts: const {1: 1},
        )),
        1,
      );
    });

    test('Hard=5', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.review,
          ratingCounts: const {2: 1},
        )),
        5,
      );
    });

    test('Good=5', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.review,
          ratingCounts: const {3: 1},
        )),
        5,
      );
    });

    test('Easy=8', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.review,
          ratingCounts: const {4: 1},
        )),
        8,
      );
    });

    test('đếm theo ratingCounts (2 Again + 1 Hard + 3 Good + 1 Easy = 30)', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.review,
          ratingCounts: const {1: 2, 2: 1, 3: 3, 4: 1},
        )),
        2 * 1 + 1 * 5 + 3 * 5 + 1 * 8,
      );
    });
  });

  group('XpCalculator.quiz', () {
    test('+5 câu đúng trên từ đến hạn, +1 câu sai, 0 đúng chưa đến hạn', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.quiz,
          correctCount: 10,
          dueCorrectCount: 4,
          incorrectCount: 2,
        )),
        4 * GamificationConstants.quizCorrectDueXp +
            2 * GamificationConstants.quizWrongXp,
      );
    });

    test('toàn câu đúng chưa đến hạn = 0 XP', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.quiz,
          correctCount: 10,
          dueCorrectCount: 0,
        )),
        0,
      );
    });

    test('toàn sai = +1 mỗi câu', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.quiz,
          incorrectCount: 8,
        )),
        8,
      );
    });

    test('câu đúng đến hạn + câu sai', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.quiz,
          correctCount: 6,
          dueCorrectCount: 6,
          incorrectCount: 4,
        )),
        6 * 5 + 4 * 1,
      );
    });
  });

  group('XpCalculator kẹp trần wordsStudied×15', () {
    test('review lạm dụng ratingCounts bị kẹp', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.review,
          wordsStudied: 1,
          ratingCounts: const {1: 5, 2: 5, 3: 5, 4: 5},
        )),
        GamificationConstants.maxXpPerWord,
      );
    });

    test('quiz dueCorrectCount quá lớn bị kẹp', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.quiz,
          wordsStudied: 1,
          dueCorrectCount: 100,
        )),
        GamificationConstants.maxXpPerWord,
      );
    });

    test('không bao giờ âm', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.quiz,
          incorrectCount: -3,
        )),
        0,
      );
      expect(calculator.xpForSession(makeSummary(wordsStudied: -2)), 0);
    });
  });

  group('XpCalculator.pronunciation', () {
    test('XP = pronunciationXp của summary', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.pronunciation,
          wordsStudied: 3,
          pronunciationXp: 22,
        )),
        22,
      );
    });

    test('kẹp trần wordsStudied×15', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.pronunciation,
          wordsStudied: 2,
          pronunciationXp: 999,
        )),
        2 * GamificationConstants.maxXpPerWord,
      );
    });

    test('pronunciationXp mặc định 0 (không âm)', () {
      expect(
        calculator.xpForSession(makeSummary(
          sessionType: SessionType.pronunciation,
          wordsStudied: 5,
        )),
        0,
      );
    });
  });
}
