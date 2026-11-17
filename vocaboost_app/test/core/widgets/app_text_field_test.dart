import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/core/theme/app_theme.dart';
import 'package:vocaboost_app/core/widgets/app_text_field.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      );

  group('AppTextField', () {
    testWidgets('reflects typed text into controller', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        wrap(AppTextField(label: 'Email', controller: controller)),
      );
      await tester.enterText(find.byType(TextField), 'ten@example.com');
      expect(controller.text, 'ten@example.com');
    });

    testWidgets('shows error text', (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(label: 'Mật khẩu', errorText: 'Sai mật khẩu.')),
      );
      expect(find.text('Sai mật khẩu.'), findsOneWidget);
    });

    testWidgets('shows helper text', (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(label: 'Email', helperText: 'Không chia sẻ email.')),
      );
      expect(find.text('Không chia sẻ email.'), findsOneWidget);
    });

    testWidgets('shows trailing icon', (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(
          label: 'Mật khẩu',
          trailingIcon: Icon(Icons.visibility),
        )),
      );
      expect(find.byIcon(Icons.visibility), findsOneWidget);
    });

    testWidgets('requests focus when tapped', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        wrap(AppTextField(label: 'Email', focusNode: focusNode)),
      );
      expect(focusNode.hasFocus, isFalse);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);
    });
  });
}
