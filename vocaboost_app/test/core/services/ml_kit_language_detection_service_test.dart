import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_language_id/google_mlkit_language_id.dart';

import 'package:vocaboost_app/core/services/ml_kit_language_detection_service.dart';

/// Fake LanguageIdentifier — subclass ghi đè identifyLanguage, KHÔNG mock
/// platform channel (kiểm tra nhánh blank không cần plugin thật).
class FakeLanguageIdentifier extends LanguageIdentifier {
  FakeLanguageIdentifier() : super(confidenceThreshold: 0.5);

  int calls = 0;
  String Function(String text)? handler;

  @override
  Future<String> identifyLanguage(String text) async {
    calls++;
    final h = handler;
    if (h != null) return h(text);
    return 'en';
  }
}

void main() {
  group('MlKitLanguageDetectionService', () {
    test('blank/whitespace → und mà KHÔNG đụng plugin', () async {
      final fake = FakeLanguageIdentifier();
      final service = MlKitLanguageDetectionService(identifier: fake);

      expect(await service.detectLanguageCode(''), 'und');
      expect(await service.detectLanguageCode('   '), 'und');
      expect(fake.calls, 0);
    });

    test('có chữ → trả mã ngôn ngữ từ plugin (chạy trên chuỗi đã trim)', () async {
      final fake = FakeLanguageIdentifier();
      fake.handler = (_) => 'vi';
      final service = MlKitLanguageDetectionService(identifier: fake);

      expect(await service.detectLanguageCode('  xin chào  '), 'vi');
      expect(fake.calls, 1);
    });

    test('plugin ném lỗi → bắt, trả und', () async {
      final fake = FakeLanguageIdentifier();
      fake.handler = (_) => throw Exception('boom');
      final service = MlKitLanguageDetectionService(identifier: fake);

      expect(await service.detectLanguageCode('hello'), 'und');
    });
  });
}
