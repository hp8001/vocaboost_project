import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/orientation_lock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('lockPortraitOrientation', () {
    test('gửi đúng một lệnh SystemChrome.setPreferredOrientations với portraitUp',
        () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await lockPortraitOrientation();

      expect(calls, hasLength(1));
      expect(
        calls.single.method,
        'SystemChrome.setPreferredOrientations',
      );
      expect(
        calls.single.arguments,
        ['DeviceOrientation.portraitUp'],
      );
    });
  });
}
