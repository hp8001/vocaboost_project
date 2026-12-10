import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/reminder_constants.dart';
import 'package:vocaboost_app/features/gamification/domain/reminder_coordinator.dart';

import '../../../helpers/fake_reminder.dart';
import '../../../helpers/pump_home.dart';

void main() {
  group('Home — nút Thông báo thử (P10-5, TODO(P11))', () {
    testWidgets('bấm → showTestIn(10s) + SnackBar "Đã đặt"', (tester) async {
      final coordinator = FakeReminderCoordinator();
      await pumpHome(tester, reminderCoordinator: coordinator);

      final button = inTempTools('Thông báo thử');
      expect(button, findsOneWidget);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(coordinator.showTestInCalls, 1);
      expect(coordinator.lastTestDelay, ReminderConstants.testReminderDelay);
      expect(find.textContaining('Đã đặt thông báo thử'), findsOneWidget);

      await tester.pumpAndSettle(); // dọn SnackBar/timer
    });

    testWidgets('chưa có quyền → SnackBar "Chưa có quyền"', (tester) async {
      final coordinator = FakeReminderCoordinator()
        ..showTestInOutcome = ReminderTestOutcome.noPermission;
      await pumpHome(tester, reminderCoordinator: coordinator);

      final button = inTempTools('Thông báo thử');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(coordinator.showTestInCalls, 1);
      expect(find.textContaining('Chưa có quyền'), findsOneWidget);

      await tester.pumpAndSettle();
    });
  });
}
