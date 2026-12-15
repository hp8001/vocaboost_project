import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/constants/asset_paths.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/auth/presentation/screens/onboarding_screen.dart';

Future<void> _pumpOnboarding(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const MaterialApp(home: OnboardingScreen()),
    ),
  );
  await tester.pump();
}

/// AssetImage đang hiển thị chính giữa (slide hiện tại) trong PageView.
Image _centerImage(WidgetTester tester) {
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  Image? best;
  var bestDistance = double.infinity;
  for (final element in find.byType(Image).evaluate()) {
    final image = element.widget as Image;
    final box = element.renderObject as RenderBox?;
    if (box == null || !box.hasSize) continue;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    final distance = (center - size.center(Offset.zero)).distance;
    if (distance < bestDistance) {
      bestDistance = distance;
      best = image;
    }
  }
  expect(best, isNotNull, reason: 'Không tìm thấy Image nào');
  return best!;
}

void main() {
  testWidgets('P14a-2 — 3 slide hiển thị đúng 3 ảnh theo thứ tự', (tester) async {
    await _pumpOnboarding(tester);

    const expected = [
      AssetPaths.onboarding1,
      AssetPaths.onboarding2,
      AssetPaths.onboarding3,
    ];
    for (var i = 0; i < expected.length; i++) {
      final image = _centerImage(tester);
      expect((image.image as AssetImage).assetName, expected[i],
          reason: 'Slide ${i + 1}');
      expect(image.excludeFromSemantics, isTrue);
      expect(image.fit, BoxFit.cover);
      // Ảnh gốc vuông 840x840: khung không được méo thành chữ nhật (tránh cắt).
      final imageSize = tester.getSize(find.byWidget(image));
      expect(imageSize.width, imageSize.height);
      expect(imageSize.width, lessThanOrEqualTo(280));
      if (i < expected.length - 1) {
        await tester.tap(find.text('Tiếp tục'));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 350));
      }
    }
  });

  testWidgets('P14a-2 — không tràn ở 360x640, chữ phóng to 1,3x', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _pumpOnboarding(tester);

    final context = tester.element(find.byType(OnboardingScreen));
    final media = MediaQuery.of(context);
    await tester.pumpWidget(
      MediaQuery(
        data: media.copyWith(textScaler: const TextScaler.linear(1.3)),
        child: MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    // Khung ảnh vẫn vuông cả khi bị co ở màn thấp (không cắt ảnh).
    final image = _centerImage(tester);
    final imageSize = tester.getSize(find.byWidget(image));
    expect(imageSize.width, imageSize.height);
  });
}
