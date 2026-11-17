import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/gamification/domain/leaderboard_entry.dart';

void main() {
  final resetAt = DateTime.utc(2026, 11, 23); // 00:00 thứ Hai UTC

  LeaderboardEntry buildEntry() => LeaderboardEntry(
        uid: 'u2',
        displayName: 'B',
        photoUrl: 'https://example.com/b.png',
        weeklyXP: 80,
        weeklyXPResetAt: resetAt,
      );

  Map<String, dynamic> entryMap({bool includePhoto = true}) => <String, dynamic>{
        'uid': 'u2',
        'displayName': 'B',
        if (includePhoto) 'photoUrl': 'https://example.com/b.png',
        'weeklyXP': 80,
        'weeklyXPResetAt': resetAt,
      };

  group('LeaderboardEntry', () {
    test('round-trip toMap → fromMap giữ nguyên instance', () {
      final entry = buildEntry();
      expect(LeaderboardEntry.fromMap(entry.toMap()), entry);
    });

    test('fromMap → toMap ổn định', () {
      final map = entryMap();
      expect(LeaderboardEntry.fromMap(map).toMap(), map);
    });

    test('photoUrl là nullable', () {
      final entry = LeaderboardEntry.fromMap(entryMap(includePhoto: false));
      expect(entry.photoUrl, isNull);
      expect(entry.toMap()['photoUrl'], isNull);
      expect(LeaderboardEntry.fromMap(entry.toMap()), entry);
    });

    test('chuyển DateTime có offset về UTC', () {
      final map = entryMap()
        ..['weeklyXPResetAt'] = DateTime.parse('2026-11-23T07:00:00+07:00');
      final entry = LeaderboardEntry.fromMap(map);
      expect(entry.weeklyXPResetAt, DateTime.utc(2026, 11, 23));
      expect(entry.weeklyXPResetAt.isUtc, isTrue);
    });

    test('thiếu field bắt buộc ném FormatException', () {
      expect(
        () => LeaderboardEntry.fromMap({...entryMap()..remove('weeklyXP')}),
        throwsFormatException,
      );
    });
  });
}
