import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vocaboost_app/features/auth/domain/auth_repository.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';
import 'package:vocaboost_app/main.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({Stream<String?>? uidStream, this.profile})
      : uidStream = uidStream ?? Stream<String?>.value(null);

  final Stream<String?> uidStream;
  final UserProfile? profile;
  int signOutCalls = 0;

  @override
  Stream<String?> observeAuthState() => uidStream;

  @override
  Future<UserProfile?> fetchProfile(String uid) async => profile;

  @override
  Future<UserProfile> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async =>
      throw UnimplementedError();

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async =>
      throw UnimplementedError();

  @override
  Future<UserProfile> signInWithGoogle() async => throw UnimplementedError();

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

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

Widget _app(SharedPreferences prefs, _FakeAuthRepository repo) {
  return ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authRepositoryProvider.overrideWithValue(repo),
    ],
    child: const VocaBoostApp(),
  );
}

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets('người dùng mới chưa xem onboarding -> /onboarding', (tester) async {
    await tester.pumpWidget(_app(prefs, _FakeAuthRepository()));
    await tester.pumpAndSettle();
    expect(find.text('Học từ mới mỗi ngày'), findsOneWidget);
    expect(find.text('Bỏ qua'), findsOneWidget);
  });

  testWidgets('đã xem onboarding & chưa đăng nhập -> /login', (tester) async {
    prefs.setBool('onboarding_seen', true);
    await tester.pumpWidget(_app(prefs, _FakeAuthRepository()));
    await tester.pumpAndSettle();
    expect(find.text('Đăng nhập'), findsWidgets);
    expect(find.text('Tiếp tục với Google'), findsOneWidget);
  });

  testWidgets('learner đã đăng nhập -> /home', (tester) async {
    final repo = _FakeAuthRepository(
      uidStream: Stream.value('u1'),
      profile: _profile(),
    );
    await tester.pumpWidget(_app(prefs, repo));
    await tester.pumpAndSettle();
    expect(find.text('Home — sẽ hoàn thiện ở P5'), findsOneWidget);
  });

  testWidgets('admin đã đăng nhập -> /admin', (tester) async {
    final repo = _FakeAuthRepository(
      uidStream: Stream.value('u1'),
      profile: _profile(role: 'admin'),
    );
    await tester.pumpWidget(_app(prefs, repo));
    await tester.pumpAndSettle();
    expect(find.text('Admin — sẽ hoàn thiện ở các P sau'), findsOneWidget);
  });

  testWidgets('tài khoản bị khóa -> về /login + signOut', (tester) async {
    final repo = _FakeAuthRepository(
      uidStream: Stream.value('u1'),
      profile: _profile(isDisabled: true),
    );
    await tester.pumpWidget(_app(prefs, repo));
    await tester.pumpAndSettle();
    expect(repo.signOutCalls, 1);
    expect(find.text('Đăng nhập'), findsWidgets);
  });
}