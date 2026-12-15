import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/widgets/app_chip.dart';

void main() {
  testWidgets('P14a-2 — pill cao 32 nhưng vùng chạm cao 48 khi có onTap',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AppChip(label: 'Tất cả', onTap: () {}),
          ),
        ),
      ),
    );

    final inkWell = tester.widget<InkWell>(find.byType(InkWell));
    expect(inkWell.onTap, isNotNull);
    expect(tester.getSize(find.byType(InkWell)).height, 48);

    final pill = tester.widget<Container>(
      find.descendant(of: find.byType(InkWell), matching: find.byType(Container)),
    );
    expect(pill.constraints?.minHeight, 32);
  });
}
