import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/constants/asset_paths.dart';
import 'package:vocaboost_app/core/constants/ui_constants.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/auth/presentation/screens/login_screen.dart';

import '../../../helpers/fake_auth_repository.dart';

void main() {
  testWidgets('D — Login hiển thị slogan mới, không còn slogan cũ',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = FakeAuthRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();

    expect(find.text(UiConstants.appSlogan), findsOneWidget);
    expect(find.text('Học từ vựng tiếng Anh thông minh'), findsNothing);
  });

  testWidgets('P14a-2 — dùng logo thật và nút Google không còn ô ảnh giả',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = FakeAuthRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();

    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images, hasLength(1));
    expect((images.single.image as AssetImage).assetName, AssetPaths.logo);
    expect(images.single.excludeFromSemantics, isTrue);
    expect(find.byIcon(Icons.image_outlined), findsNothing);
    expect(find.text('Tiếp tục với Google'), findsOneWidget);
  });
}
