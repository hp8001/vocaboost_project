import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_home.dart'; // navTab
import 'profile_screen_test.dart'; // pumpProfile, profileRouter

void main() {
  group('ProfileScreen — tab điều hướng dưới (Hồ sơ = index 4)', () {
    testWidgets('tab Trang chủ → /home', (tester) async {
      final r = profileRouter();
      await pumpProfile(tester, router: r);
      await tester.pumpAndSettle();
      await tester.tap(navTab('Trang chủ'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/home');
    });

    testWidgets('tab Chủ đề → /topics', (tester) async {
      final r = profileRouter();
      await pumpProfile(tester, router: r);
      await tester.pumpAndSettle();
      await tester.tap(navTab('Chủ đề'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/topics');
    });

    testWidgets('tab Ôn tập → /review (push)', (tester) async {
      final r = profileRouter();
      await pumpProfile(tester, router: r);
      await tester.pumpAndSettle();
      await tester.tap(navTab('Ôn tập'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/review');
    });

    testWidgets('tab Xếp hạng → /leaderboard', (tester) async {
      final r = profileRouter();
      await pumpProfile(tester, router: r);
      await tester.pumpAndSettle();
      await tester.tap(navTab('Xếp hạng'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/leaderboard');
    });
  });
}
