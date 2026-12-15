import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/core/theme/app_colors.dart';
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

    testWidgets('toggles obscure visibility when enabled', (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(
          label: 'Mật khẩu',
          obscureText: true,
          obscureToggleEnabled: true,
        )),
      );

      EditableText editable() =>
          tester.widget<EditableText>(find.byType(EditableText));

      // Mặc định ẩn → icon "mắt mở" (visibility).
      expect(editable().obscureText, isTrue);
      expect(find.byIcon(Icons.visibility), findsOneWidget);

      await tester.tap(find.byIcon(Icons.visibility));
      await tester.pump();

      // Sau khi bấm → hiện → icon "mắt gạch chéo" (visibility_off).
      expect(editable().obscureText, isFalse);
      expect(find.byIcon(Icons.visibility_off), findsOneWidget);
    });
  });

  group('AppTextField mở rộng (P7b-2a)', () {
    testWidgets('mặc định: autocorrect/enableSuggestions bật, textCapitalization none',
        (tester) async {
      await tester.pumpWidget(wrap(const AppTextField(label: 'Email')));
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.autocorrect, isTrue);
      expect(field.enableSuggestions, isTrue);
      expect(field.textCapitalization, TextCapitalization.none);
    });

    testWidgets('truyền giá trị tùy chỉnh xuống TextField', (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(
          label: 'Email',
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.sentences,
        )),
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.textCapitalization, TextCapitalization.sentences);
    });

    testWidgets('showSuccess: vẽ icon check_circle xanh + nhãn xanh', (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(label: 'Email', showSuccess: true)),
      );
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsNothing);
      final labelStyle = tester.widget<Text>(find.text('Email')).style;
      expect(labelStyle?.color, AppColors.success);
    });

    testWidgets('showErrorState: vẽ icon lỗi + nhãn đỏ, không có chữ phụ',
        (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(label: 'Email', showErrorState: true)),
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);
      final labelStyle = tester.widget<Text>(find.text('Email')).style;
      expect(
        labelStyle?.color,
        Theme.of(tester.element(find.byType(AppTextField))).colorScheme.error,
      );
    });

    testWidgets('ưu tiên: errorText > showSuccess (nhãn đỏ, không icon nào)',
        (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(
          label: 'Email',
          errorText: 'Sai rồi.',
          showSuccess: true,
        )),
      );
      expect(find.byIcon(Icons.check_circle), findsNothing);
      expect(find.byIcon(Icons.error_outline), findsNothing);
      final labelStyle = tester.widget<Text>(find.text('Email')).style;
      expect(
        labelStyle?.color,
        Theme.of(tester.element(find.byType(AppTextField))).colorScheme.error,
      );
    });

    testWidgets('ưu tiên: showErrorState > showSuccess', (tester) async {
      await tester.pumpWidget(
        wrap(const AppTextField(
          label: 'Email',
          showErrorState: true,
          showSuccess: true,
        )),
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);
    });
  });

  group('AppTextField readOnly (P7b-2b)', () {
    testWidgets('readOnly=true: truyền xuống TextField và giữ màu trạng thái', (tester) async {
      final controller = TextEditingController(text: 'mother');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        wrap(AppTextField(
          label: 'Từ tiếng Anh',
          controller: controller,
          readOnly: true,
          showSuccess: true,
        )),
      );

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      final labelStyle = tester.widget<Text>(find.text('Từ tiếng Anh')).style;
      expect(labelStyle?.color, AppColors.success);
    });
  });

  // ---- P14a-1 (A2): MỘT viền duy nhất cho ô nhập ----
  InputDecoration? innerDecoration(WidgetTester tester) =>
      tester.widget<TextField>(
        find.descendant(of: find.byType(AppTextField), matching: find.byType(TextField)),
      ).decoration;

  BoxBorder? outerBorder(WidgetTester tester) {
    for (final e in tester.elementList(
      find.descendant(of: find.byType(AppTextField), matching: find.byType(Container)),
    )) {
      final decoration = (e.widget as Container).decoration;
      if (decoration is BoxDecoration && decoration.border != null) {
        return decoration.border;
      }
    }
    fail('Không tìm thấy viền ngoài');
  }

  int borderedContainerCount(WidgetTester tester) {
    var count = 0;
    for (final e in tester.elementList(
      find.descendant(of: find.byType(AppTextField), matching: find.byType(Container)),
    )) {
      final decoration = (e.widget as Container).decoration;
      if (decoration is BoxDecoration && decoration.border != null) {
        count++;
      }
    }
    return count;
  }

  group('AppTextField một viền (P14a-1)', () {
    testWidgets('bên trong: mọi border của TextField đều InputBorder.none (mặc định)', (tester) async {
      await tester.pumpWidget(wrap(const AppTextField(label: 'Email')));
      final dec = innerDecoration(tester)!;
      expect(dec.border, InputBorder.none);
      expect(dec.enabledBorder, InputBorder.none);
      expect(dec.focusedBorder, InputBorder.none);
      expect(dec.errorBorder, InputBorder.none);
      expect(dec.focusedErrorBorder, InputBorder.none);
      expect(dec.disabledBorder, InputBorder.none);
    });

    testWidgets('chỉ MỘT Container có viền trong subtree (Container ngoài)', (tester) async {
      await tester.pumpWidget(wrap(const AppTextField(label: 'Email')));
      expect(borderedContainerCount(tester), 1);
      expect(outerBorder(tester), isNotNull);
    });

    testWidgets('focus: viền ngoài primary 2px; bên trong vẫn none', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(wrap(AppTextField(label: 'Email', focusNode: focusNode)));
      focusNode.requestFocus();
      await tester.pump();
      final border = outerBorder(tester)!;
      expect(border.top.color, Theme.of(tester.element(find.byType(AppTextField))).colorScheme.primary);
      expect(border.top.width, 2);
      expect(innerDecoration(tester)!.focusedBorder, InputBorder.none);
    });

    testWidgets('errorText: viền ngoài error 2px; bên trong vẫn none', (tester) async {
      await tester.pumpWidget(wrap(const AppTextField(label: 'Mật khẩu', errorText: 'Sai rồi.')));
      final border = outerBorder(tester)!;
      expect(border.top.color, Theme.of(tester.element(find.byType(AppTextField))).colorScheme.error);
      expect(border.top.width, 2);
      expect(innerDecoration(tester)!.errorBorder, InputBorder.none);
    });

    testWidgets('showSuccess: viền ngoài success 1px (hành vi hiện hữu); bên trong vẫn none', (tester) async {
      await tester.pumpWidget(wrap(const AppTextField(label: 'Email', showSuccess: true)));
      final border = outerBorder(tester)!;
      expect(border.top.color, AppColors.success);
      expect(border.top.width, 1);
      expect(innerDecoration(tester)!.enabledBorder, InputBorder.none);
    });

    testWidgets('enabled:false: bên trong none, viền ngoài outline 1px', (tester) async {
      await tester.pumpWidget(wrap(const AppTextField(label: 'Email', enabled: false)));
      expect(innerDecoration(tester)!.disabledBorder, InputBorder.none);
      final border = outerBorder(tester)!;
      expect(border.top.color, Theme.of(tester.element(find.byType(AppTextField))).colorScheme.outline);
      expect(border.top.width, 1);
    });
  });
}
