import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/widgets/app_progress_bar.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/gamification/domain/badge_definition.dart';
import 'package:vocaboost_app/features/gamification/domain/user_badge.dart';
import 'package:vocaboost_app/features/gamification/presentation/providers/badge_providers.dart';
import 'package:vocaboost_app/features/gamification/presentation/screens/badge_screen.dart';

import '../../../helpers/fake_badge_repositories.dart';

class _PendingMasterRepository extends FakeBadgeMasterRepository {
  _PendingMasterRepository(this.gate);

  final Completer<List<BadgeDefinition>> gate;

  @override
  Future<List<BadgeDefinition>> fetchAll() => gate.future;
}

GoRouter _standardRouter() => GoRouter(
      initialLocation: '/badges',
      routes: [
        GoRoute(path: '/badges', builder: (_, _) => const BadgeScreen()),
        GoRoute(
          path: '/home',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('HOME'))),
        ),
      ],
    );

Future<void> pumpBadgeScreen(
  WidgetTester tester, {
  FakeBadgeMasterRepository? masterRepo,
  FakeUserBadgeShelfRepository? shelfRepo,
  GoRouter? router,
  bool settle = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        badgeMasterRepositoryProvider
            .overrideWithValue(masterRepo ?? FakeBadgeMasterRepository()),
        userBadgeShelfRepositoryProvider.overrideWithValue(
            shelfRepo ?? FakeUserBadgeShelfRepository()),
      ],
      child: MaterialApp.router(routerConfig: router ?? _standardRouter()),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
}

class _HostScreen extends ConsumerWidget {
  const _HostScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Giữ badgeShelfProvider sống (giống Hồ sơ watch provider).
    ref.watch(badgeShelfProvider);
    return Scaffold(
      body: Center(
        child: FilledButton(
          key: const Key('openBadges'),
          onPressed: () => context.push('/badges'),
          child: const Text('Mở Huy hiệu'),
        ),
      ),
    );
  }
}

GoRouter _hostRouter() => GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const _HostScreen()),
        GoRoute(path: '/badges', builder: (_, _) => const BadgeScreen()),
      ],
    );

/// Fake shelf có hành vi giống Firestore: markNotified cập nhật notified=true
/// trong danh sách, để lần mở sau fetchAll trả về pending rỗng.
class _MutatingShelfRepo extends FakeUserBadgeShelfRepository {
  _MutatingShelfRepo({required super.badges});

  @override
  Future<void> markNotified(String uid, List<String> badgeIds) async {
    badges = [
      for (final b in badges)
        badgeIds.contains(b.badgeId)
            ? UserBadge(badgeId: b.badgeId, earnedAt: b.earnedAt, notified: true)
            : b,
    ];
    await super.markNotified(uid, badgeIds);
  }
}

void main() {
  group('BadgeScreen — lưới & phụ đề', () {
    testWidgets('hiện đủ số ô trong lưới', (tester) async {
      final master = [
        makeBadge(id: 'words_10'),
        makeBadge(id: 'streak_7'),
        makeBadge(id: 'words_50'),
        makeBadge(id: 'topic_1'),
        makeBadge(id: 'pron_ace'),
        makeBadge(id: 'streak_30'),
      ];
      await pumpBadgeScreen(tester,
          masterRepo: FakeBadgeMasterRepository(badges: master));
      for (final id in [
        'words_10',
        'streak_7',
        'words_50',
        'topic_1',
        'pron_ace',
        'streak_30'
      ]) {
        expect(find.byKey(Key('badgeTile_$id')), findsOneWidget);
      }
    });

    testWidgets('ô đạt và ô chưa đạt khác nhau (khóa + mờ)', (tester) async {
      final master = [makeBadge(id: 'words_10'), makeBadge(id: 'streak_7')];
      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(
              badgeId: 'words_10',
              earnedAt: DateTime.utc(2026, 11, 29, 18),
              notified: true),
        ],
      );
      await pumpBadgeScreen(tester,
          masterRepo: FakeBadgeMasterRepository(badges: master),
          shelfRepo: shelf);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(find.text('🌱'), findsOneWidget);
    });

    testWidgets('phụ đề "Đã đạt n/tổng huy hiệu"', (tester) async {
      final master = [makeBadge(id: 'words_10'), makeBadge(id: 'streak_7')];
      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(
              badgeId: 'words_10',
              earnedAt: DateTime.utc(2026, 11, 29, 18),
              notified: true),
        ],
      );
      await pumpBadgeScreen(tester,
          masterRepo: FakeBadgeMasterRepository(badges: master),
          shelfRepo: shelf);
      expect(find.text('Đã đạt 1/2 huy hiệu'), findsOneWidget);
    });

    testWidgets('master rỗng → dòng tiếng Việt, không hiện 0/0',
        (tester) async {
      await pumpBadgeScreen(tester);
      expect(find.text('Chưa có dữ liệu huy hiệu.'), findsOneWidget);
      expect(find.textContaining('0/0'), findsNothing);
    });

    testWidgets('an toàn khi n > tổng: phụ đề hiện số thật, thanh self-clamp',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => Stream.value('u1')),
            badgeShelfProvider.overrideWith(
              (ref) async => const BadgeShelfData(
                items: [],
                earned: 12,
                total: 10,
                pending: [],
              ),
            ),
          ],
          child: MaterialApp.router(routerConfig: _standardRouter()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Đã đạt 12/10 huy hiệu'), findsOneWidget);
      final bar = tester
          .widget<AppProgressBar>(find.byKey(const Key('badgeProgressBar')));
      expect(bar.value, 1.2); // giá trị thô; AppProgressBar tự clamp 0..1
      expect(tester.takeException(), isNull);
    });
  });

  group('BadgeScreen — loading / error / thử lại', () {
    testWidgets('loading: hiện spinner', (tester) async {
      final gate = Completer<List<BadgeDefinition>>();
      addTearDown(() => gate.complete(const []));
      await pumpBadgeScreen(
        tester,
        masterRepo: _PendingMasterRepository(gate),
        settle: false,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('error: hiện thông báo + Thử lại hoạt động', (tester) async {
      final masterRepo =
          FakeBadgeMasterRepository(errorToThrow: Exception('boom'));
      await pumpBadgeScreen(tester, masterRepo: masterRepo);
      expect(find.text('Không thể tải huy hiệu.'), findsOneWidget);

      masterRepo.errorToThrow = null;
      masterRepo.badges = [makeBadge(id: 'words_10')];
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Không thể tải huy hiệu.'), findsNothing);
      expect(find.byKey(const Key('badgeTile_words_10')), findsOneWidget);
    });
  });

  group('BadgeScreen — chi tiết ô', () {
    testWidgets('chạm ô mở hộp thoại chi tiết (ngày theo UTC+7)',
        (tester) async {
      final master = [makeBadge(id: 'words_10')];
      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(
              badgeId: 'words_10',
              earnedAt: DateTime.utc(2026, 11, 29, 18),
              notified: true),
        ],
      );
      await pumpBadgeScreen(tester,
          masterRepo: FakeBadgeMasterRepository(badges: master),
          shelfRepo: shelf);

      await tester.tap(find.byKey(const Key('badgeTile_words_10')));
      await tester.pumpAndSettle();
      expect(find.text('Bước đầu tiên'), findsNWidgets(2)); // ô + dialog
      expect(find.text('Học từ vựng đầu tiên'), findsOneWidget);
      expect(find.text('Đã đạt ngày 30/11/2026'), findsOneWidget);

      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(find.text('Đã đạt ngày 30/11/2026'), findsNothing);
    });
  });

  group('BadgeScreen — không tràn', () {
    testWidgets('360×640 textScale 1.3: không exception với 10 huy hiệu',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final master = [
        for (var i = 0; i < 10; i++)
          makeBadge(id: 'b$i', conditionValue: i + 1),
      ];
      await pumpBadgeScreen(tester,
          masterRepo: FakeBadgeMasterRepository(badges: master));
      expect(tester.takeException(), isNull);
    });
  });

  group('P11-2b hồi quy: popup huy hiệu chỉ hiện 1 lần', () {
    testWidgets(
        'cha giữ sống provider → mở /badges lần 1 popup + markNotified; '
        'lần 2 không popup', (tester) async {
      final master = [makeBadge(id: 'a', nameVi: 'A badge')];
      final shelf = _MutatingShelfRepo(
        badges: [
          makeUserBadge(badgeId: 'a', earnedAt: DateTime.utc(2026, 11, 1)),
        ],
      );
      final router = _hostRouter();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => Stream.value('u1')),
            badgeMasterRepositoryProvider.overrideWithValue(
              FakeBadgeMasterRepository(badges: master),
            ),
            userBadgeShelfRepositoryProvider.overrideWithValue(shelf),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Lần 1: popup hiện, đóng → markNotified đúng 1 lần.
      await tester.tap(find.byKey(const Key('openBadges')));
      await tester.pumpAndSettle();
      expect(find.text('Huy hiệu mới!'), findsOneWidget);
      expect(shelf.markedNotifiedCalls, isEmpty);

      await tester.tap(find.text('Tuyệt vời'));
      await tester.pumpAndSettle();
      expect(shelf.markedNotifiedCalls, [
        ['a']
      ]);
      expect(find.text('Huy hiệu mới!'), findsNothing);

      // Quay lại màn cha (vẫn giữ provider sống).
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('openBadges')), findsOneWidget);

      // Lần 2: KHÔNG hiện lại popup.
      await tester.tap(find.byKey(const Key('openBadges')));
      await tester.pumpAndSettle();
      expect(find.text('Huy hiệu mới!'), findsNothing);
      expect(shelf.markedNotifiedCalls, [
        ['a']
      ]);
    });
  });
}

