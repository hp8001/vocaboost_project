import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_home.dart';

void main() {
  group('Home — nút Thông báo thử đã chuyển sang cài đặt nhắc học', () {
    testWidgets('Home không còn nút Thông báo thử', (tester) async {
      await pumpHome(tester);
      expect(inTempTools('Thông báo thử'), findsNothing);
    });
  });
}
