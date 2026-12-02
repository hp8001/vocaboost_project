import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/features/learning/presentation/screens/home_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';
import '../../../helpers/pump_home.dart';

/// P-FIX (P7b-4) — Home không tràn bố cục khi bàn phím đang đóng.
///
/// Log thật từ `flutter run`: 'A RenderFlex overflowed by 26 pixels on the
/// bottom', widget lỗi là Column ở home_screen.dart:20:16 (constraints
/// h<=301.3, mainAxisSize min) — xảy ra thoáng qua khi bấm X lúc bàn phím
/// còn mở ở Điền từ / Nghe và gõ: Home hiện ra bên dưới trong lúc bàn phím
/// đang đóng và vùng body của Home bị thu hẹp (Scaffold mặc định
/// resizeToAvoidBottomInset=true). Fix: resizeToAvoidBottomInset:false.

const _navButtons = ['Ôn tập', 'Trắc nghiệm', 'Điền từ', 'Nghe và gõ', 'Huy hiệu'];

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void setSmallScreen(
  WidgetTester tester, {
  required double textScale,
  bool keyboard = false,
}) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  if (keyboard) {
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
  }
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.resetViewInsets);
}

void expectAllNavButtonsPresent() {
  for (final label in _navButtons) {
    expect(inTempTools(label), findsOneWidget);
  }
}

void main() {
  group('Home không tràn khi bàn phím đang đóng', () {
    testWidgets('viewInsets bottom 300 @360×640 textScale 1.0', (tester) async {
      setSmallScreen(tester, textScale: 1.0, keyboard: true);
      await pumpHome(
        tester,
        progress: FakeProgressRepository(),
        topics: FakeTopicRepository(topics: [makeTopic()]),
        vocab: FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
      );
      expect(tester.takeException(), isNull);
      expectAllNavButtonsPresent();
    });

    testWidgets('viewInsets bottom 300 @360×640 textScale 1.3', (tester) async {
      setSmallScreen(tester, textScale: 1.3, keyboard: true);
      await pumpHome(
        tester,
        progress: FakeProgressRepository(),
        topics: FakeTopicRepository(topics: [makeTopic()]),
        vocab: FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
      );
      expect(tester.takeException(), isNull);
      expectAllNavButtonsPresent();
    });

    testWidgets('không bàn phím @360×640 textScale 1.3', (tester) async {
      setSmallScreen(tester, textScale: 1.3);
      await pumpHome(
        tester,
        progress: FakeProgressRepository(),
        topics: FakeTopicRepository(topics: [makeTopic()]),
        vocab: FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
      );
      expect(tester.takeException(), isNull);
      expectAllNavButtonsPresent();
    });
  });

  group('chuyển cảnh (Home dưới màn có bàn phím rồi pop)', () {
    testWidgets('pop về Home giữa lúc bàn phím còn mở không tràn', (tester) async {
      setSmallScreen(tester, textScale: 1.3, keyboard: true);

      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '/quiz/fill',
            builder: (context, _) => Scaffold(
              body: SafeArea(
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => context.pop(),
                        ),
                      ),
                    ),
                    const Expanded(child: Center(child: Text('FILL'))),
                  ],
                ),
              ),
            ),
          ),
        ],
      );

      await pumpHome(
        tester,
        router: router,
        progress: FakeProgressRepository(),
      );
      expectAllNavButtonsPresent();

      // Đi vào /quiz/fill (màn có AppTextField) trong khi bàn phím đang mở.
      await tester.ensureVisible(find.text('Điền từ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Điền từ'));
      await tester.pumpAndSettle();
      expect(find.text('FILL'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);

      // Bấm X — pop về Home trong khi bàn phím (viewInsets 300) còn mở.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectAllNavButtonsPresent();

      // Bàn phím đóng hẳn.
      tester.view.viewInsets = const FakeViewPadding();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expectAllNavButtonsPresent();

      // P8-3: Home chờ 400ms sau pop để refresh — pump hết timer.
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);
    });
  });
}
