import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/asset_paths.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('P14a-2 — 4 asset trong app load được; 2 file icon không đóng gói',
      () async {
    for (final path in [
      AssetPaths.logo,
      AssetPaths.onboarding1,
      AssetPaths.onboarding2,
      AssetPaths.onboarding3,
    ]) {
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, greaterThan(0), reason: path);
    }
    for (final path in [
      'assets/images/icon_app.png',
      'assets/images/icon_foreground.png',
    ]) {
      // rootBundle.load ném FlutterError đồng bộ với asset không khai báo.
      expect(() => rootBundle.load(path), throwsA(isA<FlutterError>()),
          reason: path);
    }
  });
}
