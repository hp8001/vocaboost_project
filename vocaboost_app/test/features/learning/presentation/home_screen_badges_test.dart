import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_home.dart';

void main() {
  group('Home — khu Luyện tập: Huy hiệu đã chuyển sang Hồ sơ', () {
    testWidgets('Home không còn nút Huy hiệu', (tester) async {
      await pumpHome(tester);
      expect(inTempTools('Huy hiệu'), findsNothing);
    });
  });
}
