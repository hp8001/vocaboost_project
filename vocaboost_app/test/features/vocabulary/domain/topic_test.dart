import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';

void main() {
  const topic = Topic(
    id: 'family',
    nameVi: 'Gia đình',
    nameEn: 'Family',
    icon: '👨👩👧',
    totalWords: 20,
    order: 1,
    isActive: true,
  );

  Map<String, dynamic> topicMap() => <String, dynamic>{
        'id': 'family',
        'nameVi': 'Gia đình',
        'nameEn': 'Family',
        'icon': '👨👩👧',
        'totalWords': 20,
        'order': 1,
        'isActive': true,
      };

  group('Topic', () {
    test('round-trip toMap → fromMap giữ nguyên instance', () {
      expect(Topic.fromMap(topic.toMap()), topic);
    });

    test('fromMap → toMap ổn định', () {
      final map = topicMap();
      expect(Topic.fromMap(map).toMap(), map);
    });

    test('thiếu field bắt buộc ném FormatException', () {
      expect(
        () => Topic.fromMap({...topicMap()..remove('isActive')}),
        throwsFormatException,
      );
    });
  });
}
