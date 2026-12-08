import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/gamification/domain/badge_definition.dart';
import 'package:vocaboost_app/features/gamification/domain/session_reward_calculator.dart';
import 'package:vocaboost_app/features/learning/domain/session_summary.dart';

GamificationStats stats({
  int totalXP = 0,
  int currentStreak = 0,
  int longestStreak = 0,
  DateTime? lastStudyDate,
  int totalWordsLearned = 0,
  int dailyGoal = 10,
}) =>
    GamificationStats(
      totalXP: totalXP,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      lastStudyDate: lastStudyDate,
      totalWordsLearned: totalWordsLearned,
      dailyGoal: dailyGoal,
    );

// 00:00 VN của ngày 27/11/2026 = 2026-11-26 17:00Z.
final yesterday = DateTime.utc(2026, 11, 25, 17); // 00:00 VN ngày 26/11
final today = DateTime.utc(2026, 11, 26, 17); // 00:00 VN ngày 27/11

SessionSummary learnSummary({int wordsStudied = 10, bool topicCompleted = false}) =>
    SessionSummary(
      startedAt: DateTime.utc(2026, 11, 27, 8),
      finishedAt: DateTime.utc(2026, 11, 27, 8, 5),
      wordsStudied: wordsStudied,
      correctCount: wordsStudied,
      incorrectCount: 0,
      ratingCounts: const {},
      topicCompleted: topicCompleted,
    );

SessionSummary quizSummary({
  int wordsStudied = 10,
  int dueCorrectCount = 0,
  int incorrectCount = 0,
}) =>
    SessionSummary(
      startedAt: DateTime.utc(2026, 11, 27, 8),
      finishedAt: DateTime.utc(2026, 11, 27, 8, 5),
      wordsStudied: wordsStudied,
      correctCount: dueCorrectCount,
      incorrectCount: incorrectCount,
      dueCorrectCount: dueCorrectCount,
      ratingCounts: const {},
      sessionType: SessionType.quiz,
    );

const emptyMaster = <BadgeDefinition>[];

void main() {
  const calculator = SessionRewardCalculator();

  test('kịch bản học 10 từ: mục tiêu + streak 6→7 + hoàn thành chủ đề', () {
    final result = calculator.calculate(
      summary: learnSummary(topicCompleted: true),
      stats: stats(
        currentStreak: 6,
        longestStreak: 6,
        lastStudyDate: yesterday,
        totalWordsLearned: 90,
        dailyGoal: 10,
      ),
      learnedTodayBefore: 0,
      badgeMaster: emptyMaster,
      ownedBadgeIds: const {},
    );

    expect(result.sessionRecord, isNotNull);
    // XP từ từ vựng: 10 từ × 10 = 100 — KHÔNG chứa thưởng.
    expect(result.xpEarned, 100);
    // Thưởng: 20 + 50 + 100 = 170 vào totalXP (không vào xpEarned).
    expect(result.bonusXp, {
      XpBonusType.dailyGoal: 20,
      XpBonusType.streakMilestone: 50,
      XpBonusType.topicCompleted: 100,
    });
    expect(result.totalXpGain, 270);
    expect(result.newTotalXP, 270);
    expect(result.newStreak, 7);
    expect(result.newLongestStreak, 7);
    expect(result.newLastStudyDate, today);
    expect(result.wordsLearnedDelta, 10);
    expect(result.newLevel, 3); // 270 → ngưỡng 0/100/250
    expect(result.leveledUp, isTrue);
  });

  test('kịch bản quiz: wordsLearnedDelta = 0, sessionType review, không thưởng ngày',
      () {
    final result = calculator.calculate(
      summary: quizSummary(wordsStudied: 10, dueCorrectCount: 4, incorrectCount: 2),
      stats: stats(
        currentStreak: 3,
        longestStreak: 3,
        lastStudyDate: yesterday,
        dailyGoal: 10,
      ),
      learnedTodayBefore: 9, // đã học 9 từ hôm nay nhưng quiz không tính
      badgeMaster: emptyMaster,
      ownedBadgeIds: const {},
    );

    expect(result.sessionRecord!.sessionType, 'review');
    expect(result.wordsLearnedDelta, 0);
    expect(result.xpEarned, 4 * 5 + 2 * 1); // 22
    expect(result.bonusXp[XpBonusType.dailyGoal], 0); // quiz không đóng góp tiến độ
    expect(result.bonusXp[XpBonusType.streakMilestone], 0); // 3→4 không phải mốc
    expect(result.bonusXp[XpBonusType.topicCompleted], 0);
    expect(result.totalXpGain, 22);
    expect(result.newTotalXP, 22);
    expect(result.newStreak, 4); // quiz có ≥1 từ vẫn tính streak
    expect(result.newLevel, 1);
    expect(result.leveledUp, isFalse);
  });

  test('wordsStudied 0 → sessionRecord null, không đổi gì', () {
    final result = calculator.calculate(
      summary: learnSummary(wordsStudied: 0),
      stats: stats(currentStreak: 5, longestStreak: 5, lastStudyDate: today),
      learnedTodayBefore: 5,
      badgeMaster: emptyMaster,
      ownedBadgeIds: const {},
    );
    expect(result.sessionRecord, isNull);
    expect(result.xpEarned, 0);
    expect(result.newStreak, 5);
    expect(result.newLastStudyDate, today);
    expect(result.wordsLearnedDelta, 0);
  });

  test('huy hiệu mới được tính sau phiên (words_learned)', () {
    final masterBadges = <BadgeDefinition>[
      BadgeDefinition(
        id: 'words_10',
        nameVi: 'Người mới bắt đầu',
        icon: '★',
        description: '',
        conditionType: 'words_learned',
        conditionValue: 10,
      ),
    ];
    final result = calculator.calculate(
      summary: learnSummary(),
      stats: stats(totalWordsLearned: 0),
      learnedTodayBefore: 0,
      badgeMaster: masterBadges,
      ownedBadgeIds: const {},
    );
    expect(result.newBadges.map((b) => b.id), ['words_10']);
  });

  test('phiên pronunciation: streak tăng, không thưởng ngày, totalWordsLearned không đổi, huy hiệu pronunciation_ace khi best=100', () {
    final masterBadges = <BadgeDefinition>[
      BadgeDefinition(
        id: 'pronunciation_ace',
        nameVi: 'Phát âm xuất sắc',
        icon: '🎤',
        description: '',
        conditionType: 'pronunciation',
        conditionValue: 100,
      ),
    ];
    final result = calculator.calculate(
      summary: SessionSummary(
        startedAt: DateTime.utc(2026, 11, 27, 8),
        finishedAt: DateTime.utc(2026, 11, 27, 8, 5),
        wordsStudied: 2,
        correctCount: 2,
        incorrectCount: 0,
        ratingCounts: const {},
        sessionType: SessionType.pronunciation,
        pronunciationXp: 30,
        bestPronunciationScore: 100,
      ),
      stats: stats(
        currentStreak: 3,
        longestStreak: 3,
        lastStudyDate: yesterday,
        totalWordsLearned: 50,
        dailyGoal: 10,
      ),
      learnedTodayBefore: 0,
      badgeMaster: masterBadges,
      ownedBadgeIds: const {},
    );

    expect(result.sessionRecord!.sessionType, 'pronunciation');
    expect(result.wordsLearnedDelta, 0);
    expect(result.xpEarned, 30);
    expect(result.bonusXp[XpBonusType.dailyGoal], 0); // pronunciation không đóng góp tiến độ ngày
    expect(result.bonusXp[XpBonusType.streakMilestone], 0); // 3→4 không phải mốc
    expect(result.bonusXp[XpBonusType.topicCompleted], 0);
    expect(result.newStreak, 4); // phiên có ≥1 từ vẫn tính streak
    expect(result.newTotalXP, 30);
    expect(result.newBadges.map((b) => b.id), ['pronunciation_ace']);
  });
}
