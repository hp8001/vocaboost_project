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
  testWidgets('Home: bấm Trắc nghiệm → /quiz/mc', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: '/quiz/mc',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('QUIZ'))),
        ),
      ],
    );

    await pumpHome(tester, router: router, progress: FakeProgressRepository());

    expect(find.text('Trắc nghiệm'), findsOneWidget);
    await tester.ensureVisible(find.text('Trắc nghiệm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trắc nghiệm'));
    await settle(tester);
    await settle(tester);

    expect(router.state.matchedLocation, '/quiz/mc');
  });
}
