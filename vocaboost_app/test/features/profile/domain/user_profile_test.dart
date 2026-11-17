import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';

void main() {
  final resetAt = DateTime.utc(2026, 11, 23); // 00:00 thứ Hai UTC
  final createdAt = DateTime.utc(2026, 11, 17, 9, 0);
  final lastStudy = DateTime.utc(2026, 11, 16);

  UserProfile buildProfile() => UserProfile(
        uid: 'u1',
        displayName: 'Nguyễn Văn A',
        email: 'a@example.com',
        photoUrl: 'https://example.com/a.png',
        role: 'learner',
        level: 3,
        totalXP: 1200,
        currentStreak: 4,
        longestStreak: 9,
        lastStudyDate: lastStudy,
        weeklyXP: 150,
        weeklyXPResetAt: resetAt,
        totalWordsLearned: 42,
        dailyGoal: 10,
        isDisabled: false,
        createdAt: createdAt,
      );

  Map<String, dynamic> profileMap({
    bool includePhoto = true,
    bool includeLastStudy = true,
  }) =>
      <String, dynamic>{
        'uid': 'u1',
        'displayName': 'Nguyễn Văn A',
        'email': 'a@example.com',
        if (includePhoto) 'photoUrl': 'https://example.com/a.png',
        'role': 'learner',
        'level': 3,
        'totalXP': 1200,
        'currentStreak': 4,
        'longestStreak': 9,
        if (includeLastStudy) 'lastStudyDate': lastStudy,
        'weeklyXP': 150,
        'weeklyXPResetAt': resetAt,
        'totalWordsLearned': 42,
        'dailyGoal': 10,
        'isDisabled': false,
        'createdAt': createdAt,
      };

  group('UserProfile', () {
    test('round-trip toMap → fromMap giữ nguyên instance', () {
      final profile = buildProfile();
      expect(UserProfile.fromMap(profile.toMap()), profile);
    });

    test('fromMap → toMap ổn định', () {
      final map = profileMap();
      expect(UserProfile.fromMap(map).toMap(), map);
    });

    test('áp dụng giá trị mặc định khi map thiếu role/dailyGoal/isDisabled', () {
      final map = profileMap()
        ..remove('role')
        ..remove('dailyGoal')
        ..remove('isDisabled');
      final profile = UserProfile.fromMap(map);
      expect(profile.role, 'learner');
      expect(profile.dailyGoal, 10);
      expect(profile.isDisabled, false);
    });

    test('photoUrl và lastStudyDate là nullable', () {
      final profile = UserProfile.fromMap(
        profileMap(includePhoto: false, includeLastStudy: false),
      );
      expect(profile.photoUrl, isNull);
      expect(profile.lastStudyDate, isNull);
      expect(profile.toMap()['photoUrl'], isNull);
      expect(profile.toMap()['lastStudyDate'], isNull);
      expect(UserProfile.fromMap(profile.toMap()), profile);
    });

    test('chuyển DateTime có offset về UTC', () {
      final map = profileMap()
        ..['createdAt'] = DateTime.parse('2026-11-17T16:00:00+07:00')
        ..['weeklyXPResetAt'] = DateTime.parse('2026-11-23T07:00:00+07:00')
        ..['lastStudyDate'] = DateTime.parse('2026-11-16T23:00:00+07:00');
      final profile = UserProfile.fromMap(map);
      expect(profile.createdAt, DateTime.utc(2026, 11, 17, 9, 0));
      expect(profile.weeklyXPResetAt, DateTime.utc(2026, 11, 23));
      expect(profile.lastStudyDate, DateTime.utc(2026, 11, 16, 16, 0));
      expect(profile.createdAt.isUtc, isTrue);
      expect(profile.lastStudyDate!.isUtc, isTrue);
    });

    test('thiếu field bắt buộc ném FormatException', () {
      expect(
        () => UserProfile.fromMap({...profileMap()..remove('email')}),
        throwsFormatException,
      );
    });
  });
}
