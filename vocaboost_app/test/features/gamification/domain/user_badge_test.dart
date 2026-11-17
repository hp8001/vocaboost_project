import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/gamification/domain/user_badge.dart';

void main() {
  final earnedAt = DateTime.utc(2026, 11, 17, 2, 0);

  UserBadge buildBadge() => UserBadge(
        badgeId: 'streak_7',
        earnedAt: earnedAt,
        notified: false,
      );

  Map<String, dynamic> badgeMap() => <String, dynamic>{
        'badgeId': 'streak_7',
        'earnedAt': earnedAt,
        'notified': false,
      };

  group('UserBadge', () {
    test('round-trip toMap → fromMap giữ nguyên instance', () {
      final badge = buildBadge();
      expect(UserBadge.fromMap(badge.toMap()), badge);
    });

    test('fromMap → toMap ổn định', () {
      final map = badgeMap();
      expect(UserBadge.fromMap(map).toMap(), map);
    });

    test('chuyển DateTime có offset về UTC', () {
      final map = badgeMap()
        ..['earnedAt'] = DateTime.parse('2026-11-17T09:00:00+07:00');
      final badge = UserBadge.fromMap(map);
      expect(badge.earnedAt, DateTime.utc(2026, 11, 17, 2, 0));
      expect(badge.earnedAt.isUtc, isTrue);
    });

    test('thiếu field bắt buộc ném FormatException', () {
      expect(
        () => UserBadge.fromMap({...badgeMap()..remove('notified')}),
        throwsFormatException,
      );
    });
  });
}
