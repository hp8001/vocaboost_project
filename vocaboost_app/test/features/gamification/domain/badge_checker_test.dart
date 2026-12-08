import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/gamification/domain/badge_checker.dart';
import 'package:vocaboost_app/features/gamification/domain/badge_definition.dart';

BadgeDefinition badge(String id, String type, int value) => BadgeDefinition(
      id: id,
      nameVi: id,
      icon: '★',
      description: '',
      conditionType: type,
      conditionValue: value,
    );

// Giống đúng thứ tự badges_master trong seed (plan v33).
final master = <BadgeDefinition>[
  badge('first_word', 'words_learned', 1),
  badge('words_10', 'words_learned', 10),
  badge('words_50', 'words_learned', 50),
  badge('words_100', 'words_learned', 100),
  badge('words_500', 'words_learned', 500),
  badge('streak_3', 'streak', 3),
  badge('streak_7', 'streak', 7),
  badge('streak_30', 'streak', 30),
  badge('pronunciation_ace', 'pronunciation', 100),
  badge('topic_complete', 'topic_done', 1),
];

List<String> ids(List<BadgeDefinition> badges) =>
    badges.map((b) => b.id).toList();

void main() {
  const checker = BadgeChecker();

  group('BadgeChecker.words_learned', () {
    test('biên đúng ngưỡng', () {
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 0,
          topicsCompletedInSession: 0,
        )),
        isEmpty,
      );
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 1,
          currentStreak: 0,
          topicsCompletedInSession: 0,
        )),
        ['first_word'],
      );
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 9,
          currentStreak: 0,
          topicsCompletedInSession: 0,
        )),
        ['first_word'],
      );
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 10,
          currentStreak: 0,
          topicsCompletedInSession: 0,
        )),
        ['first_word', 'words_10'],
      );
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 50,
          currentStreak: 0,
          topicsCompletedInSession: 0,
        )),
        ['first_word', 'words_10', 'words_50'],
      );
    });
  });

  group('BadgeChecker.streak', () {
    test('biên đúng ngưỡng', () {
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 2,
          topicsCompletedInSession: 0,
        )),
        isEmpty,
      );
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 3,
          topicsCompletedInSession: 0,
        )),
        ['streak_3'],
      );
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 30,
          topicsCompletedInSession: 0,
        )),
        ['streak_3', 'streak_7', 'streak_30'],
      );
    });
  });

  group('BadgeChecker.topic_done', () {
    test('topicsCompletedInSession 0 → không trao', () {
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 0,
          topicsCompletedInSession: 0,
        )),
        isEmpty,
      );
    });

    test('topicsCompletedInSession 1 → topic_complete (conditionValue 1)', () {
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 0,
          topicsCompletedInSession: 1,
        )),
        ['topic_complete'],
      );
    });

    test('conditionValue > 1 chưa hỗ trợ → bỏ qua, không ném lỗi', () {
      final unsupported = <BadgeDefinition>[
        badge('topic_2', 'topic_done', 2),
      ];
      expect(
        checker.check(
          badgeMaster: unsupported,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 0,
          topicsCompletedInSession: 2,
        ),
        isEmpty,
      );
    });
  });

  group('BadgeChecker bỏ qua pronunciation/conditionType lạ', () {
    test('pronunciation không bao giờ được trao ở P8-1a (P9 sẽ bổ sung)', () {
      final pronunciationOnly = <BadgeDefinition>[
        badge('pronunciation_ace', 'pronunciation', 100),
      ];
      expect(
        checker.check(
          badgeMaster: pronunciationOnly,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 0,
          topicsCompletedInSession: 0,
        ),
        isEmpty,
      );
    });

    test('conditionType lạ → bỏ qua, không ném lỗi', () {
      final weird = <BadgeDefinition>[
        badge('mystery', 'quantum_fluctuation', 1),
      ];
      expect(
        checker.check(
          badgeMaster: weird,
          ownedBadgeIds: const {},
          totalWordsLearned: 999,
          currentStreak: 0,
          topicsCompletedInSession: 0,
        ),
        isEmpty,
      );
    });
  });

  group('BadgeChecker không trùng + đúng thứ tự master', () {
    test('không trao trùng huy hiệu đã có', () {
      final result = checker.check(
        badgeMaster: master,
        ownedBadgeIds: const {'first_word', 'words_10'},
        totalWordsLearned: 100,
        currentStreak: 0,
        topicsCompletedInSession: 0,
      );
      expect(ids(result), ['words_50', 'words_100']);
    });

    test('kịch bản tổng: giữ đúng thứ tự master, bỏ qua pronunciation', () {
      final result = checker.check(
        badgeMaster: master,
        ownedBadgeIds: const {},
        totalWordsLearned: 100,
        currentStreak: 30,
        topicsCompletedInSession: 1,
      );
      expect(
        ids(result),
        [
          'first_word',
          'words_10',
          'words_50',
          'words_100',
          'streak_3',
          'streak_7',
          'streak_30',
          'topic_complete',
        ],
      );
    });
  });

  group('BadgeChecker.pronunciation', () {
    test('best = 100 → mở khóa pronunciation_ace', () {
      expect(
        ids(checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 0,
          topicsCompletedInSession: 0,
          bestPronunciationScore: 100,
        )),
        ['pronunciation_ace'],
      );
    });

    test('best = 99 → không mở khóa', () {
      expect(
        checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 0,
          topicsCompletedInSession: 0,
          bestPronunciationScore: 99,
        ),
        isEmpty,
      );
    });

    test('best = 0 → không mở khóa', () {
      expect(
        checker.check(
          badgeMaster: master,
          ownedBadgeIds: const {},
          totalWordsLearned: 0,
          currentStreak: 0,
          topicsCompletedInSession: 0,
          bestPronunciationScore: 0,
        ),
        isEmpty,
      );
    });

    test('badge loại khác không đổi khi truyền bestPronunciationScore (best 99 không kích hoạt pronunciation)', () {
      final result = checker.check(
        badgeMaster: master,
        ownedBadgeIds: const {},
        totalWordsLearned: 10,
        currentStreak: 0,
        topicsCompletedInSession: 0,
        bestPronunciationScore: 99,
      );
      expect(ids(result), ['first_word', 'words_10']);
    });
  });
}
