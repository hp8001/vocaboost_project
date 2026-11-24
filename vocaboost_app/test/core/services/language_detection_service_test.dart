import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/services/language_detection_service.dart';

void main() {
  const service = HeuristicLanguageDetectionService();

  Future<String> detect(String text) => service.detectLanguageCode(text);

  group('HeuristicLanguageDetectionService', () {
    test('tiếng Anh đơn', () async {
      expect(await detect('mother'), 'en');
      expect(await detect('Hello'), 'en');
    });

    test('cụm hai từ tiếng Anh', () async {
      expect(await detect('good morning'), 'en');
    });

    test('từ có dấu gạch nối', () async {
      expect(await detect('well-known'), 'en');
    });

    test('từ có dấu nháy thẳng', () async {
      expect(await detect("don't"), 'en');
    });

    test('từ có dấu nháy cong U+2019', () async {
      expect(await detect('don\u2019t'), 'en');
    });

    test('tiếng Việt có dấu', () async {
      expect(await detect('mẹ'), 'vi');
      expect(await detect('xin chào'), 'vi');
    });

    test('tiếng Việt viết hoa', () async {
      expect(await detect('XIN CHÀO'), 'vi');
    });

    test('chuỗi chỉ có số → und', () async {
      expect(await detect('123'), 'und');
    });

    test('chuỗi rỗng / chỉ khoảng trắng → und', () async {
      expect(await detect(''), 'und');
      expect(await detect('   '), 'und');
    });

    test('ký tự lạ → und', () async {
      expect(await detect('hello!'), 'und');
      expect(await detect('привет'), 'und');
    });
  });
}
