import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/core/theme/app_theme.dart';
import 'package:vocaboost_app/core/widgets/app_button.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: Center(child: child)),
      );

  group('AppButton', () {
    testWidgets('renders label for every variant', (tester) async {
      for (final variant in AppButtonVariant.values) {
        await tester.pumpWidget(
          wrap(AppButton(label: 'Nút $variant', variant: variant)),
        );
        expect(find.text('Nút $variant'), findsOneWidget);
      }
    });

    testWidgets('triggers onPressed when tapped', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        wrap(AppButton(label: 'Đăng nhập', onPressed: () => tapped = true)),
      );
      await tester.tap(find.text('Đăng nhập'));
      expect(tapped, isTrue);
    });

    testWidgets('has at least 48dp tall touch target', (tester) async {
      await tester.pumpWidget(wrap(const AppButton(label: 'Bấm')));
      final size = tester.getSize(find.byType(AppButton));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('disabled button does not crash when tapped', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        wrap(AppButton(label: 'Tắt', onPressed: null)),
      );
      await tester.tap(find.text('Tắt'), warnIfMissed: false);
      expect(tapped, isFalse);
    });

    testWidgets('nhãn dài không tràn khi nút bị bóp hẹp (horizontalPadding nhỏ)', (tester) async {
      await tester.pumpWidget(
        wrap(
          SizedBox(
            width: 56,
            child: AppButton(
              label: 'Học lại',
              variant: AppButtonVariant.outlined,
              horizontalPadding: 8,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
