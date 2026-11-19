import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile_snapshot.dart';

UserProfile _profile({String role = 'learner', bool isDisabled = false}) {
  final now = DateTime.now().toUtc();
  return UserProfile(
    uid: 'u1',
    displayName: 'Minh',
    email: 'minh@example.com',
    role: role,
    level: 1,
    totalXP: 0,
    currentStreak: 0,
    longestStreak: 0,
    weeklyXP: 0,
    weeklyXPResetAt: now,
    totalWordsLearned: 0,
    dailyGoal: 10,
    isDisabled: isDisabled,
    createdAt: now,
  );
}

void main() {
  group('isSafeProvisional (P4-fix3 — tin cache không đối xứng)', () {
    test('snapshot server (fromCache=false) luôn an toàn kể cả null/admin/disabled', () {
      expect(
        isSafeProvisional(const UserProfileSnapshot(profile: null, fromCache: false)),
        isTrue,
      );
      expect(
        isSafeProvisional(
          UserProfileSnapshot(profile: _profile(role: 'admin'), fromCache: false),
        ),
        isTrue,
      );
      expect(
        isSafeProvisional(
          UserProfileSnapshot(profile: _profile(isDisabled: true), fromCache: false),
        ),
        isTrue,
      );
      expect(
        isSafeProvisional(
          UserProfileSnapshot(profile: _profile(), fromCache: false),
        ),
        isTrue,
      );
    });

    test('cache null (doc chưa có) -> KHÔNG an toàn, chờ server', () {
      expect(
        isSafeProvisional(const UserProfileSnapshot(profile: null, fromCache: true)),
        isFalse,
      );
    });

    test('cache role admin -> KHÔNG an toàn (tránh /admin thoáng qua)', () {
      expect(
        isSafeProvisional(
          UserProfileSnapshot(profile: _profile(role: 'admin'), fromCache: true),
        ),
        isFalse,
      );
    });

    test('cache isDisabled=true -> KHÔNG an toàn (không signOut theo cache)', () {
      expect(
        isSafeProvisional(
          UserProfileSnapshot(profile: _profile(isDisabled: true), fromCache: true),
        ),
        isFalse,
      );
    });

    test('cache learner hợp lệ -> an toàn (cho vào /home học offline)', () {
      expect(
        isSafeProvisional(
          UserProfileSnapshot(profile: _profile(), fromCache: true),
        ),
        isTrue,
      );
    });
  });
}
