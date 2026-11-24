import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/widgets/app_top_bar.dart';

Future<void> pumpTopBar(
  WidgetTester tester, {
  String title = 'Ôn tập',
  Widget? leading,
  Widget? trailing,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        appBar: AppTopBar(title: title, leading: leading, trailing: trailing),
        body: const SizedBox(),
      ),
    ),
  );
}

void main() {
  group('AppTopBar trailing (P-FIX P7b-2b)', () {
    testWidgets('chữ trailing một dòng ở 360×640 textScale 1.3', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpTopBar(tester, trailing: const Text('Còn 12 từ'));

      final render =
          tester.renderObject<RenderParagraph>(find.text('Còn 12 từ'));
      final painter = TextPainter(
        text: TextSpan(text: 'Ag', style: render.text.style),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(
          tester.platformDispatcher.textScaleFactor,
        ),
      )..layout();
      // Cao bằng đúng một dòng cùng style → không bị bẻ hai dòng.
      expect(render.size.height, closeTo(painter.height, 0.5));
      // Lề phải 16 theo HTML (class 'bm onv').
      expect(tester.getRect(find.text('Còn 12 từ')).right, 360 - 16);
    });

    testWidgets('chữ trailing một dòng ở textScale 0.85', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 0.85;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpTopBar(tester, trailing: const Text('Còn 12 từ'));

      final render =
          tester.renderObject<RenderParagraph>(find.text('Còn 12 từ'));
      final painter = TextPainter(
        text: TextSpan(text: 'Ag', style: render.text.style),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(
          tester.platformDispatcher.textScaleFactor,
        ),
      )..layout();
      expect(render.size.height, closeTo(painter.height, 0.5));
    });

    testWidgets('tiêu đề và trailing không giao nhau ở 360×640 @1.3', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpTopBar(tester, trailing: const Text('Còn 12 từ'));

      final titleRect = tester.getRect(find.text('Ôn tập'));
      final trailingRect = tester.getRect(find.text('Còn 12 từ'));
      expect(titleRect.overlaps(trailingRect), isFalse);
    });

    testWidgets('trailing IconButton giữ hộp 48×48 và vị trí như cũ', (tester) async {
      await pumpTopBar(
        tester,
        trailing: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {},
        ),
      );

      final rect = tester.getRect(find.byType(IconButton));
      final barWidth = tester.getSize(find.byType(AppTopBar)).width;
      expect(rect.width, 48);
      expect(rect.height, 48);
      expect(rect.left, barWidth - 12 - 48);
      expect(rect.top, 8);
    });

    testWidgets('trailing null vẫn như cũ', (tester) async {
      await pumpTopBar(tester);
      expect(find.text('Ôn tập'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
