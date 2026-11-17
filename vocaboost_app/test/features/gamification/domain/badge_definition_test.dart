import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/gamification/domain/badge_definition.dart';

void main() {
  const badge = BadgeDefinition(
    id: 'streak_7',
    nameVi: 'Tuần lễ chăm chỉ',
    icon: '🔥',
    description: 'Học 7 ngày liên tiếp.',
    conditionType: 'streak',
    conditionValue: 7,
  );

  Map<String, dynamic> badgeMap() => <String, dynamic>{
        'id': 'streak_7',
        'nameVi': 'Tuần lễ chăm chỉ',
        'icon': '🔥',
        'description': 'Học 7 ngày liên tiếp.',
        'conditionType': 'streak',
        'conditionValue': 7,
      };

  group('BadgeDefinition', () {
    test('round-trip toMap → fromMap giữ nguyên instance', () {
      expect(BadgeDefinition.fromMap(badge.toMap()), badge);
    });

    test('fromMap → toMap ổn định', () {
      final map = badgeMap();
      expect(BadgeDefinition.fromMap(map).toMap(), map);
    });

    test('thiếu field bắt buộc ném FormatException', () {
      expect(
        () => BadgeDefinition.fromMap({...badgeMap()..remove('conditionValue')}),
        throwsFormatException,
      );
    });
  });
}
