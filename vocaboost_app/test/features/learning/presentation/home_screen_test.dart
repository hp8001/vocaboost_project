import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/features/learning/presentation/screens/home_screen.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/review_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/pump_home.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('Home: bấm Ôn tập (khu tạm) → /review', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(path: '/review', builder: (_, _) => const ReviewScreen()),
      ],
    );

    await pumpHome(tester, router: router, progress: FakeProgressRepository());

    expect(inTempTools('Ôn tập'), findsOneWidget);
    await tester.ensureVisible(inTempTools('Ôn tập'));
    await tester.pumpAndSettle();
    await tester.tap(inTempTools('Ôn tập'));
    await settle(tester);
    await settle(tester);

    expect(router.state.matchedLocation, '/review');
  });

  testWidgets('Home: bấm Luyện phát âm (khu tạm) → /pronunciation', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: '/pronunciation',
          builder: (_, _) => const Scaffold(body: Center(child: Text('PRONUNCIATION'))),
        ),
      ],
    );

    await pumpHome(tester, router: router, progress: FakeProgressRepository());

    expect(inTempTools('Luyện phát âm'), findsOneWidget);
    await tester.ensureVisible(inTempTools('Luyện phát âm'));
    await tester.pumpAndSettle();
    await tester.tap(inTempTools('Luyện phát âm'));
    await settle(tester);
    await settle(tester);

    expect(router.state.matchedLocation, '/pronunciation');
  });

  testWidgets('Home: bấm Thống kê (khu tạm) → /stats', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: '/stats',
          builder: (_, _) => const Scaffold(body: Center(child: Text('STATS'))),
        ),
      ],
    );

    await pumpHome(tester, router: router, progress: FakeProgressRepository());

    expect(inTempTools('Thống kê'), findsOneWidget);
    await tester.ensureVisible(inTempTools('Thống kê'));
    await tester.pumpAndSettle();
    await tester.tap(inTempTools('Thống kê'));
    await settle(tester);
    await settle(tester);

    expect(router.state.matchedLocation, '/stats');
  });

  testWidgets('Home: bấm Từ yếu (khu tạm) → /weak', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: '/weak',
          builder: (_, _) => const Scaffold(body: Center(child: Text('WEAK'))),
        ),
      ],
    );

    await pumpHome(tester, router: router, progress: FakeProgressRepository());

    expect(inTempTools('Từ yếu'), findsOneWidget);
    await tester.ensureVisible(inTempTools('Từ yếu'));
    await tester.pumpAndSettle();
    await tester.tap(inTempTools('Từ yếu'));
    await settle(tester);
    await settle(tester);

    expect(router.state.matchedLocation, '/weak');
  });

}
