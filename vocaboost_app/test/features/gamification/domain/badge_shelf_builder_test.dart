import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/gamification/domain/badge_shelf_builder.dart';

import '../../../helpers/fake_badge_repositories.dart';

void main() {
  const builder = BadgeShelfBuilder();

  group('BadgeShelfBuilder.build', () {
    test(
        'sắp theo nhóm words_learned → streak → topic_done → pronunciation → lạ; '
        'trong nhóm theo conditionValue, hòa theo id', () {
      final master = [
        makeBadge(
            id: 'pron_ace', conditionType: 'pronunciation', conditionValue: 100),
        makeBadge(id: 'topic_1', conditionType: 'topic_done', conditionValue: 1),
        makeBadge(
            id: 'words_500', conditionType: 'words_learned', conditionValue: 500),
        makeBadge(
            id: 'words_10', conditionType: 'words_learned', conditionValue: 10),
        makeBadge(id: 'streak_30', conditionType: 'streak', conditionValue: 30),
        makeBadge(id: 'unknown_z', conditionType: 'random', conditionValue: 5),
        makeBadge(
            id: 'words_10b', conditionType: 'words_learned', conditionValue: 10),
        makeBadge(id: 'streak_7', conditionType: 'streak', conditionValue: 7),
        makeBadge(id: 'unknown_a', conditionType: 'weird', conditionValue: 1),
      ];
      final items = builder.build(master: master, userBadges: const []);
      expect(items.map((i) => i.definition.id).toList(), [
        'words_10',
        'words_10b',
        'words_500',
        'streak_7',
        'streak_30',
        'topic_1',
        'pron_ace',
        'unknown_a',
        'unknown_z',
      ]);
    });

    test('huy hiệu của user ngoài master bị bỏ qua (không crash)', () {
      final master = [makeBadge(id: 'words_10')];
      final items = builder.build(
        master: master,
        userBadges: [
          makeUserBadge(
              badgeId: 'words_10', earnedAt: DateTime.utc(2026, 10, 1)),
          makeUserBadge(
              badgeId: 'ghost_badge', earnedAt: DateTime.utc(2026, 10, 2)),
        ],
      );
      expect(items.length, 1);
      expect(items.single.earned, isTrue);
    });

    test('đếm đã đạt chỉ tính trong master; tổng = master.length', () {
      final master = [
        makeBadge(id: 'words_10'),
        makeBadge(id: 'words_50'),
        makeBadge(id: 'streak_7'),
      ];
      final items = builder.build(
        master: master,
        userBadges: [
          makeUserBadge(
              badgeId: 'words_10', earnedAt: DateTime.utc(2026, 10, 1)),
          makeUserBadge(
              badgeId: 'ghost', earnedAt: DateTime.utc(2026, 10, 2)),
        ],
      );
      expect(items.where((i) => i.earned).length, 1);
      expect(items.length, 3); // tổng theo master, không hard-code 10
    });

    test('master rỗng → danh sách rỗng', () {
      final items = builder.build(master: const [], userBadges: const []);
      expect(items, isEmpty);
    });
  });

  group('BadgeShelfBuilder.pendingNotifications', () {
    test('lọc notified == false, bỏ ngoài master, sắp theo earnedAt rồi id', () {
      final master = [
        makeBadge(id: 'words_10'),
        makeBadge(id: 'streak_7'),
        makeBadge(id: 'words_50'),
      ];
      final pending = builder.pendingNotifications(
        master: master,
        userBadges: [
          makeUserBadge(
              badgeId: 'words_10',
              earnedAt: DateTime.utc(2026, 11, 2),
              notified: true),
          makeUserBadge(
              badgeId: 'streak_7', earnedAt: DateTime.utc(2026, 11, 3)),
          makeUserBadge(
              badgeId: 'words_50', earnedAt: DateTime.utc(2026, 11, 1)),
          makeUserBadge(
              badgeId: 'ghost', earnedAt: DateTime.utc(2026, 11, 1)),
        ],
      );
      expect(pending.map((b) => b.id).toList(), ['words_50', 'streak_7']);
    });

    test('không có huy hiệu chưa thông báo → rỗng', () {
      final master = [makeBadge(id: 'words_10')];
      final pending = builder.pendingNotifications(
        master: master,
        userBadges: [
          makeUserBadge(
              badgeId: 'words_10',
              earnedAt: DateTime.utc(2026, 11, 1),
              notified: true),
        ],
      );
      expect(pending, isEmpty);
    });
  });
}
