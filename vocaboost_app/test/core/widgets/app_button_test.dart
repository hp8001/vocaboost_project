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

    // ---- P14a-1 (A1): vùng chạm & hiệu ứng đúng hình nút ----
    testWidgets('expanded:true: nút nhìn thấy và vùng chạm đầy bề ngang khung cha 300, cao lần lượt 40/48', (tester) async {
      await tester.pumpWidget(
        wrap(
          SizedBox(
            width: 300,
            child: AppButton(label: 'Đăng nhập', expanded: true, onPressed: () {}),
          ),
        ),
      );
      final inkWell = find.descendant(
        of: find.byType(AppButton),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(inkWell).width, 300);
      expect(tester.getSize(inkWell).height, 40);
      final gesture = find.byKey(const ValueKey('AppButtonTouchTarget'));
      expect(tester.getSize(gesture).width, 300);
      expect(tester.getSize(gesture).height, 48);
    });

    testWidgets('expanded:false: vùng chạm ngang = bề ngang nút (chạm cách mép 10px không gọi)', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        wrap(
          SizedBox(
            width: 300,
            height: 100,
            child: Center(
              child: AppButton(label: 'Đăng nhập', onPressed: () => tapped++),
            ),
          ),
        ),
      );
      final buttonRect = tester.getRect(
        find.descendant(of: find.byType(AppButton), matching: find.byType(InkWell)),
      );
      await tester.tapAt(Offset(buttonRect.left - 10, buttonRect.center.dy));
      await tester.pump();
      expect(tapped, 0);
      await tester.tapAt(Offset(buttonRect.right + 10, buttonRect.center.dy));
      await tester.pump();
      expect(tapped, 0);
      await tester.tapAt(buttonRect.center);
      await tester.pump();
      expect(tapped, 1);
    });

    testWidgets('đệm dọc vô hình: chạm ngay trên/dưới nút trong 48 → gọi', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(wrap(AppButton(label: 'Bấm', onPressed: () => tapped++)));
      final gestureRect = tester.getRect(
        find.byKey(const ValueKey('AppButtonTouchTarget')),
      );
      await tester.tapAt(Offset(gestureRect.center.dx, gestureRect.top + 2));
      await tester.pump();
      expect(tapped, 1);
      await tester.tapAt(Offset(gestureRect.center.dx, gestureRect.bottom - 2));
      await tester.pump();
      expect(tapped, 2);
    });

    testWidgets('bấm vào nút → onPressed đúng 1 lần (không kích hoạt kép)', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(wrap(AppButton(label: 'Bấm', onPressed: () => tapped++)));
      await tester.tap(find.text('Bấm'));
      await tester.pump();
      expect(tapped, 1);
    });

    testWidgets('Semantics: đúng 1 nút button, enabled khi có onPressed', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(AppButton(label: 'Bấm', onPressed: () {})));
      final semantics = tester.getSemantics(find.byType(AppButton));
      expect(semantics.flagsCollection.isButton, isTrue);
      expect(semantics.flagsCollection.isEnabled.toBoolOrNull(), isTrue);
      handle.dispose();
    });

    testWidgets('Semantics: đúng 1 nút button, disabled khi onPressed null', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(const AppButton(label: 'Bấm')));
      final semantics = tester.getSemantics(find.byType(AppButton));
      expect(semantics.flagsCollection.isButton, isTrue);
      expect(semantics.flagsCollection.isEnabled.toBoolOrNull(), isFalse);
      handle.dispose();
    });

    testWidgets('expanded:true: nội dung căn giữa trong nút (không lệch trái)', (tester) async {
      await tester.pumpWidget(
        wrap(
          SizedBox(
            width: 300,
            child: AppButton(label: 'Đăng nhập', expanded: true, onPressed: () {}),
          ),
        ),
      );
      final buttonRect = tester.getRect(
        find.descendant(of: find.byType(AppButton), matching: find.byType(InkWell)),
      );
      final textRect = tester.getRect(find.text('Đăng nhập'));
      expect((textRect.center.dx - buttonRect.center.dx).abs(), lessThan(1.0));
    });

    testWidgets('expanded:false: vùng chạm bám đúng bề ngang nút (không phình)', (tester) async {
      await tester.pumpWidget(wrap(AppButton(label: 'Bấm', onPressed: () {})));
      final buttonRect = tester.getRect(
        find.descendant(of: find.byType(AppButton), matching: find.byType(InkWell)),
      );
      final gestureRect = tester.getRect(
        find.byKey(const ValueKey('AppButtonTouchTarget')),
      );
      expect(gestureRect.left, buttonRect.left);
      expect(gestureRect.right, buttonRect.right);
      expect(gestureRect.height, greaterThanOrEqualTo(48));
    });

    testWidgets('expanded:false: nút gọn bao quanh chữ (không giãn full) trong cha rộng 360; chạm cách mép 20px không gọi', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        wrap(
          SizedBox(
            width: 360,
            height: 120,
            child: Center(
              child: AppButton(label: 'Thử lại', onPressed: () => tapped++),
            ),
          ),
        ),
      );
      final inkWell = find.descendant(
        of: find.byType(AppButton),
        matching: find.byType(InkWell),
      );
      final inkWellRect = tester.getRect(inkWell);
      // Bắt bug Container.alignment: nếu bị giãn full-width → width 360, fail.
      expect(inkWellRect.width, lessThan(200));
      // Vùng chạm bám đúng bề ngang nút.
      final gestureRect = tester.getRect(find.byKey(const ValueKey('AppButtonTouchTarget')));
      expect(gestureRect.left, inkWellRect.left);
      expect(gestureRect.right, inkWellRect.right);
      // Chạm cách mép phải nút 20px (vẫn trong cha 360) → ngoài nút, không gọi.
      await tester.tapAt(Offset(inkWellRect.right + 20, inkWellRect.center.dy));
      await tester.pump();
      expect(tapped, 0);
    });

    testWidgets('expanded:true: bề ngang = cha và chữ căn giữa (tâm chữ = tâm nút)', (tester) async {
      await tester.pumpWidget(
        wrap(
          SizedBox(
            width: 360,
            child: AppButton(label: 'Đăng nhập', expanded: true, onPressed: () {}),
          ),
        ),
      );
      final inkWell = find.descendant(
        of: find.byType(AppButton),
        matching: find.byType(InkWell),
      );
      final inkWellRect = tester.getRect(inkWell);
      expect(inkWellRect.width, 360);
      final textRect = tester.getRect(find.text('Đăng nhập'));
      expect((textRect.center.dx - inkWellRect.center.dx).abs(), lessThan(1.0));
    });
  });
}
