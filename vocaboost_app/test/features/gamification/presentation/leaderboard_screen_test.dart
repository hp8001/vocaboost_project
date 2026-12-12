import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/gamification/data/leaderboard_repository.dart';
import 'package:vocaboost_app/features/gamification/domain/leaderboard_entry.dart';
import 'package:vocaboost_app/features/gamification/presentation/providers/leaderboard_providers.dart';
import 'package:vocaboost_app/features/gamification/presentation/screens/leaderboard_screen.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';

import '../../../helpers/pump_home.dart'; // navTab

final _now = DateTime.utc(2026, 11, 20, 8, 0); // thứ Sáu 15:00 VN
final _resetAt = DateTime.utc(2026, 11, 22, 17, 0); // 23/11 00:00 VN

LeaderboardEntry _entry(
  String uid, {
  int xp = 100,
  String name = '',
  DateTime? resetAt,
  String? photoUrl,
}) =>
    LeaderboardEntry(
      uid: uid,
      displayName: name.isEmpty ? 'Người $uid' : name,
      photoUrl: photoUrl,
      weeklyXP: xp,
      weeklyXPResetAt: resetAt ?? _resetAt,
    );

UserProfile _profile({
  String uid = 'u1',
  String displayName = 'Minh',
  String? photoUrl,
  int weeklyXP = 590,
}) =>
    UserProfile(
      uid: uid,
      displayName: displayName,
      email: '$uid@example.com',
      photoUrl: photoUrl,
      role: 'learner',
      level: 5,
      totalXP: 1200,
      currentStreak: 3,
      longestStreak: 5,
      lastStudyDate: DateTime.utc(2026, 11, 19, 8, 0),
      weeklyXP: weeklyXP,
      weeklyXPResetAt: _resetAt,
      totalWordsLearned: 100,
      dailyGoal: 10,
      isDisabled: false,
      createdAt: DateTime.utc(2026, 10, 1),
    );

class _FakeLeaderboardRepository implements LeaderboardRepository {
  _FakeLeaderboardRepository({this.entries = const [], this.errorToThrow});

  List<LeaderboardEntry> entries;
  Object? errorToThrow;
  int calls = 0;

  @override
  Future<List<LeaderboardEntry>> fetchTop20() async {
    calls++;
    final e = errorToThrow;
    if (e != null) throw e;
    return entries;
  }
}

class _CountingLeaderboardRepository implements LeaderboardRepository {
  _CountingLeaderboardRepository(this.onFetch);

  final void Function() onFetch;

  @override
  Future<List<LeaderboardEntry>> fetchTop20() async {
    onFetch();
    return const [];
  }
}

class _PendingLeaderboardRepository implements LeaderboardRepository {
  final gate = Completer<List<LeaderboardEntry>>();

  @override
  Future<List<LeaderboardEntry>> fetchTop20() => gate.future;
}

GoRouter _router() => GoRouter(
      initialLocation: '/leaderboard',
      routes: [
        GoRoute(
          path: '/leaderboard',
          builder: (_, _) => const LeaderboardScreen(),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('HOME'))),
        ),
        GoRoute(
          path: '/topics',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('TOPICS'))),
        ),
        GoRoute(
          path: '/review',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('REVIEW'))),
        ),
        GoRoute(
          path: '/profile',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('PROFILE'))),
        ),
      ],
    );

Future<GoRouter> pumpLeaderboard(
  WidgetTester tester, {
  GoRouter? router,
  UserProfile? profile,
  LeaderboardRepository? repo,
  bool settle = true,
}) async {
  final r = router ?? _router();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(profile ?? _profile()),
        ),
        leaderboardRepositoryProvider.overrideWithValue(
          repo ?? _FakeLeaderboardRepository(),
        ),
        nowProvider.overrideWithValue(() => _now),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return r;
}

Color? _rowColor(WidgetTester tester, String uid) {
  final container = tester.widget<Container>(
    find.byKey(Key('leaderboardRow_$uid')),
  );
  return (container.decoration! as BoxDecoration).color;
}

void main() {
  group('LeaderboardScreen L08 — nội dung', () {
    testWidgets('hiển thị hàng top: hạng, tên, XP có dấu chấm', (tester) async {
      final repo = _FakeLeaderboardRepository(
        entries: [
          _entry('a', xp: 1240, name: 'Nguyễn An'),
          _entry('b', xp: 1105, name: 'Trần Bình'),
        ],
      );
      await pumpLeaderboard(tester, repo: repo);

      expect(find.text('Nguyễn An'), findsOneWidget);
      expect(find.text('Trần Bình'), findsOneWidget);
      expect(find.text('1.240 XP'), findsOneWidget);
      expect(find.text('1.105 XP'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('hàng của mình trong top: nền primaryContainer + nhãn Bạn',
        (tester) async {
      final repo = _FakeLeaderboardRepository(
        entries: [
          _entry('a', xp: 1240, name: 'Nguyễn An'),
          _entry('u1', xp: 590, name: 'Minh'),
        ],
      );
      await pumpLeaderboard(tester, repo: repo);

      expect(find.byKey(const Key('leaderboardRow_u1')), findsOneWidget);
      expect(find.text('Bạn'), findsOneWidget);
      expect(_rowColor(tester, 'u1'), isNot(_rowColor(tester, 'a')));
    });

    testWidgets('ghi chú Cập nhật định kỳ', (tester) async {
      await pumpLeaderboard(
        tester,
        repo: _FakeLeaderboardRepository(entries: [_entry('a')]),
      );
      expect(
        find.text(
          'Bảng xếp hạng được cập nhật định kỳ, có thể chậm vài giờ so với điểm của bạn.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('mình ngoài top → hàng riêng "Bạn · n XP" không hạng',
        (tester) async {
      final repo = _FakeLeaderboardRepository(
        entries: [
          _entry('a', xp: 1240, name: 'Nguyễn An'),
          _entry('b', xp: 1105, name: 'Trần Bình'),
        ],
      );
      await pumpLeaderboard(
        tester,
        repo: repo,
        profile: _profile(weeklyXP: 590),
      );

      expect(find.byKey(const Key('leaderboardOutsideRow')), findsOneWidget);
      expect(find.text('Bạn · 590 XP'), findsOneWidget);
    });

    testWidgets('hàng top có avatar chữ cái đầu', (tester) async {
      final repo = _FakeLeaderboardRepository(
        entries: [
          _entry('a', xp: 1240, name: 'Nguyễn An'),
          _entry('b', xp: 1105, name: 'Trần Bình'),
        ],
      );
      await pumpLeaderboard(tester, repo: repo);

      expect(
        find.descendant(
          of: find.byKey(const Key('leaderboardRow_a')),
          matching: find.text('N'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('leaderboardRow_b')),
          matching: find.text('T'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'photoUrl https → có Image mạng; lỗi tải → fallback chữ cái đầu',
        (tester) async {
      final repo = _FakeLeaderboardRepository(
        entries: [
          _entry(
            'a',
            xp: 1240,
            name: 'Nguyễn An',
            photoUrl: 'https://lh3.googleusercontent.com/a.png',
          ),
        ],
      );
      await pumpLeaderboard(tester, repo: repo);

      expect(
        find.descendant(
          of: find.byKey(const Key('leaderboardRow_a')),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('leaderboardRow_a')),
          matching: find.text('N'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('photoUrl không phải https (vd "av1") → hiện chữ cái đầu',
        (tester) async {
      final repo = _FakeLeaderboardRepository(
        entries: [
          _entry(
            'a',
            xp: 1240,
            name: 'Nguyễn An',
            photoUrl: 'av1',
          ),
        ],
      );
      await pumpLeaderboard(tester, repo: repo);

      expect(
        find.descendant(
          of: find.byKey(const Key('leaderboardRow_a')),
          matching: find.byType(Image),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('leaderboardRow_a')),
          matching: find.text('N'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('hàng của mình (trong top) có avatar chữ cái đầu',
        (tester) async {
      final repo = _FakeLeaderboardRepository(
        entries: [
          _entry('a', xp: 1240, name: 'Nguyễn An'),
          _entry('u1', xp: 590, name: 'Minh'),
        ],
      );
      await pumpLeaderboard(tester, repo: repo);

      expect(
        find.descendant(
          of: find.byKey(const Key('leaderboardRow_u1')),
          matching: find.text('M'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('hàng riêng ngoài top có avatar chữ cái đầu từ hồ sơ',
        (tester) async {
      final repo = _FakeLeaderboardRepository(
        entries: [_entry('a', xp: 1240, name: 'Nguyễn An')],
      );
      await pumpLeaderboard(
        tester,
        repo: repo,
        profile: _profile(weeklyXP: 590, displayName: 'Minh'),
      );

      expect(
        find.descendant(
          of: find.byKey(const Key('leaderboardOutsideRow')),
          matching: find.text('M'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('hàng riêng ngoài top dùng photoUrl của hồ sơ', (tester) async {
      final repo = _FakeLeaderboardRepository(
        entries: [_entry('a', xp: 1240, name: 'Nguyễn An')],
      );
      await pumpLeaderboard(
        tester,
        repo: repo,
        profile: _profile(
          weeklyXP: 590,
          displayName: 'Minh',
          photoUrl: 'https://lh3.googleusercontent.com/u.png',
        ),
      );

      expect(
        find.descendant(
          of: find.byKey(const Key('leaderboardOutsideRow')),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
    });

    testWidgets('empty (không hàng sau lọc) → chỉ dòng trống, không hàng riêng',
        (tester) async {
      await pumpLeaderboard(
        tester,
        repo: _FakeLeaderboardRepository(),
        profile: _profile(weeklyXP: 590),
      );

      expect(
        find.text('Chưa có ai có điểm tuần này. Hãy học và ôn tập để lên bảng.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('leaderboardOutsideRow')), findsNothing);
      expect(find.textContaining('Bạn ·'), findsNothing);
    });

    testWidgets('loading → spinner', (tester) async {
      final repo = _PendingLeaderboardRepository();
      addTearDown(() => repo.gate.complete(const []));
      await pumpLeaderboard(tester, repo: repo, settle: false);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('error → thông báo + Thử lại hoạt động', (tester) async {
      final repo = _FakeLeaderboardRepository(errorToThrow: Exception('boom'));
      await pumpLeaderboard(tester, repo: repo);

      expect(find.text('Không thể tải bảng xếp hạng.'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);

      repo.errorToThrow = null;
      repo.entries = [_entry('a', xp: 100, name: 'Nguyễn An')];
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();

      expect(find.text('Nguyễn An'), findsOneWidget);
      expect(find.text('Không thể tải bảng xếp hạng.'), findsNothing);
    });
  });

  group('LeaderboardScreen L08 — điều hướng tab', () {
    testWidgets('tab Trang chủ → /home', (tester) async {
      final r = await pumpLeaderboard(
        tester,
        repo: _FakeLeaderboardRepository(entries: [_entry('a')]),
      );
      await tester.tap(navTab('Trang chủ'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/home');
    });

    testWidgets('tab Chủ đề → /topics', (tester) async {
      final r = await pumpLeaderboard(
        tester,
        repo: _FakeLeaderboardRepository(entries: [_entry('a')]),
      );
      await tester.tap(navTab('Chủ đề'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/topics');
    });

    testWidgets('tab Ôn tập → /review (push)', (tester) async {
      final r = await pumpLeaderboard(
        tester,
        repo: _FakeLeaderboardRepository(entries: [_entry('a')]),
      );
      await tester.tap(navTab('Ôn tập'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/review');
    });

    testWidgets('tab Hồ sơ → /profile', (tester) async {
      final r = await pumpLeaderboard(
        tester,
        repo: _FakeLeaderboardRepository(entries: [_entry('a')]),
      );
      await tester.tap(navTab('Hồ sơ'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/profile');
    });
  });

  group('LeaderboardScreen L08 — không tràn', () {
    testWidgets('360×640 textScale 1.3: không exception kể cả tên dài',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final repo = _FakeLeaderboardRepository(
        entries: [
          _entry('a', xp: 1240, name: 'Nguyễn Văn An Rất Dài Tên'),
          _entry('b', xp: 1105, name: 'Trần Thị Bình Rất Dài'),
          _entry('c', xp: 980, name: 'Lê Văn Chi Rất Dài Tên'),
        ],
      );
      await pumpLeaderboard(
        tester,
        repo: repo,
        profile: _profile(weeklyXP: 590),
      );

      expect(find.byKey(const Key('leaderboardOutsideRow')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('leaderboardProvider — đọc repository đúng 1 lần', () {
    test('không đọc lại khi hồ sơ phát nhiều giá trị', () async {
      final controller = StreamController<UserProfile?>();
      addTearDown(() => controller.close());

      var calls = 0;
      final repo = _CountingLeaderboardRepository(() => calls++);

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value('u1')),
          currentUserProfileProvider.overrideWith((ref) => controller.stream),
          leaderboardRepositoryProvider.overrideWithValue(repo),
          nowProvider.overrideWithValue(() => _now),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(leaderboardProvider, (_, _) {});
      addTearDown(sub.close);

      // Phát hồ sơ đầu tiên để provider thoát khỏi chờ đợi.
      controller.add(_profile(weeklyXP: 100));
      final data = await container.read(leaderboardProvider.future);
      expect(data.hasError, isFalse);
      expect(calls, 1);

      // Hồ sơ phát thêm giá trị mới — KHÔNG được đọc lại repository.
      controller.add(_profile(weeklyXP: 200));
      controller.add(_profile(weeklyXP: 300));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(calls, 1);
    });
  });
}


