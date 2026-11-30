import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/features/learning/presentation/screens/home_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/pump_home.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('Home: bấm Nghe và gõ → /quiz/listen', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: '/quiz/listen',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('LISTEN'))),
        ),
      ],
    );

    await pumpHome(tester, router: router, progress: FakeProgressRepository());

    expect(find.text('Nghe và gõ'), findsOneWidget);
    await tester.ensureVisible(find.text('Nghe và gõ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nghe và gõ'));
    await settle(tester);
    await settle(tester);

    expect(router.state.matchedLocation, '/quiz/listen');
  });
}
