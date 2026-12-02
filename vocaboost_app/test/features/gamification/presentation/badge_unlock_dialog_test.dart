import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/gamification/presentation/providers/badge_providers.dart';
import 'package:vocaboost_app/features/gamification/presentation/screens/badge_screen.dart';

import '../../../helpers/fake_badge_repositories.dart';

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

Future<GoRouter> _pump(
  WidgetTester tester,
  FakeUserBadgeShelfRepository shelfRepo, {
  FakeBadgeMasterRepository? masterRepo,
}) async {
  final router = _standardRouter();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        badgeMasterRepositoryProvider.overrideWithValue(
            masterRepo ?? FakeBadgeMasterRepository()),
        userBadgeShelfRepositoryProvider.overrideWithValue(shelfRepo),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  group('Hộp thoại "Huy hiệu mới!"', () {
    testWidgets(
        'hiện lần lượt đúng thứ tự; markNotified sau khi đóng mỗi cái',
        (tester) async {
      final master = [
        makeBadge(id: 'a', nameVi: 'A badge'),
        makeBadge(id: 'b', nameVi: 'B badge'),
      ];
      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(badgeId: 'a', earnedAt: DateTime.utc(2026, 11, 1)),
          makeUserBadge(badgeId: 'b', earnedAt: DateTime.utc(2026, 11, 2)),
        ],
      );
      await _pump(tester, shelf,
          masterRepo: FakeBadgeMasterRepository(badges: master));

      expect(find.text('Huy hiệu mới!'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.text('A badge')),
        findsOneWidget,
      );
      expect(shelf.markedNotifiedCalls, isEmpty);

      await tester.tap(find.text('Tuyệt vời'));
      await tester.pumpAndSettle();
      expect(shelf.markedNotifiedCalls, [
        ['a']
      ]);

      expect(find.text('Huy hiệu mới!'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.text('B badge')),
        findsOneWidget,
      );
      await tester.tap(find.text('Tuyệt vời'));
      await tester.pumpAndSettle();
      expect(shelf.markedNotifiedCalls, [
        ['a'],
        ['b']
      ]);
      expect(find.text('Huy hiệu mới!'), findsNothing);
    });

    testWidgets('đóng bằng Back hệ thống vẫn gọi markNotified', (tester) async {
      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(badgeId: 'a', earnedAt: DateTime.utc(2026, 11, 1)),
        ],
      );
      await _pump(tester, shelf,
          masterRepo: FakeBadgeMasterRepository(
              badges: [makeBadge(id: 'a', nameVi: 'A badge')]));
      expect(find.text('Huy hiệu mới!'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(shelf.markedNotifiedCalls, [
        ['a']
      ]);
    });
  });

    testWidgets('đóng bằng chạm ra ngoài vẫn gọi markNotified', (tester) async {
      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(badgeId: 'a', earnedAt: DateTime.utc(2026, 11, 1)),
        ],
      );
      await _pump(tester, shelf,
          masterRepo: FakeBadgeMasterRepository(
              badges: [makeBadge(id: 'a', nameVi: 'A badge')]));
      expect(find.text('Huy hiệu mới!'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(shelf.markedNotifiedCalls, [
        ['a']
      ]);
    });

    testWidgets('màn bị hủy giữa chừng → không ghi markNotified',
        (tester) async {
      final master = [
        makeBadge(id: 'a', nameVi: 'A badge'),
        makeBadge(id: 'b', nameVi: 'B badge'),
      ];
      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(badgeId: 'a', earnedAt: DateTime.utc(2026, 11, 1)),
          makeUserBadge(badgeId: 'b', earnedAt: DateTime.utc(2026, 11, 2)),
        ],
      );
      await _pump(tester, shelf,
          masterRepo: FakeBadgeMasterRepository(badges: master));
      expect(find.text('Huy hiệu mới!'), findsOneWidget);

      // Hủy toàn bộ cây widget → màn BadgeScreen bị hủy giữa chừng.
      await tester.pumpWidget(const SizedBox());
      expect(find.text('Huy hiệu mới!'), findsNothing);
      expect(shelf.markedNotifiedCalls, isEmpty);
    });

    testWidgets('không hiện khi không có huy hiệu mới', (tester) async {
      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(
              badgeId: 'a',
              earnedAt: DateTime.utc(2026, 11, 1),
              notified: true),
        ],
      );
      await _pump(tester, shelf);
      expect(find.text('Huy hiệu mới!'), findsNothing);
    });

    testWidgets('không hiện lại sau khi đóng kể cả khi kéo làm mới',
        (tester) async {
      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(badgeId: 'a', earnedAt: DateTime.utc(2026, 11, 1)),
        ],
      );
      await _pump(tester, shelf,
          masterRepo: FakeBadgeMasterRepository(
              badges: [makeBadge(id: 'a', nameVi: 'A badge')]));
      expect(find.text('Huy hiệu mới!'), findsOneWidget);

      await tester.tap(find.text('Tuyệt vời'));
      await tester.pumpAndSettle();
      expect(find.text('Huy hiệu mới!'), findsNothing);

      // Kéo để làm mới: dữ liệu fake vẫn còn pending nhưng không hiện lại.
      await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Huy hiệu mới!'), findsNothing);
    });

    testWidgets('bỏ hiệu ứng khi disableAnimations', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

      final shelf = FakeUserBadgeShelfRepository(
        badges: [
          makeUserBadge(badgeId: 'a', earnedAt: DateTime.utc(2026, 11, 1)),
        ],
      );
      await _pump(tester, shelf,
          masterRepo: FakeBadgeMasterRepository(
              badges: [makeBadge(id: 'a', nameVi: 'A badge')]));
      expect(find.text('Huy hiệu mới!'), findsOneWidget);
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    });
}
