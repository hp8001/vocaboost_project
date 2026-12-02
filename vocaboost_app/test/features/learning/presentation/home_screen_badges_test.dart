import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_home.dart';

void main() {
  group('Home — khu Công cụ tạm: Huy hiệu', () {
    testWidgets('nút Huy hiệu mở /badges; Back quay về Home', (tester) async {
      final r = homeRouter();
      await pumpHome(tester, router: r);
      await tester.ensureVisible(inTempTools('Huy hiệu'));
      await tester.pumpAndSettle();
      await tester.tap(inTempTools('Huy hiệu'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/badges');

      await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/home');
    });
  });
}
