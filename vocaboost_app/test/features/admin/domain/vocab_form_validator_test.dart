import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/admin/domain/vocab_form_validator.dart';

Map<String, String> _valid() => {
      'word': 'mother',
      'meaning': 'mẹ',
      'ipa': '/ˈmʌðər/',
      'exampleEn': 'My mother cooks dinner.',
      'exampleVi': 'Mẹ tôi nấu bữa tối.',
      'partOfSpeech': 'n',
      'cefrLevel': 'A1',
    };

Map<String, String> _run(Map<String, String> v) => validateVocabForm(
      word: v['word']!,
      meaning: v['meaning']!,
      ipa: v['ipa']!,
      exampleEn: v['exampleEn']!,
      exampleVi: v['exampleVi']!,
      partOfSpeech: v['partOfSpeech']!,
      cefrLevel: v['cefrLevel']!,
    );

void main() {
  group('validateVocabForm — hợp lệ', () {
    test('đầy đủ & hợp lệ → không lỗi', () {
      expect(_run(_valid()), isEmpty);
    });

    test('trim khoảng trắng đầu/cuối', () {
      final v = _valid();
      v['word'] = '  mother  ';
      v['meaning'] = ' mẹ ';
      expect(_run(v), isEmpty);
    });
  });

  group('validateVocabForm — bắt buộc', () {
    test('mỗi trường rỗng → lỗi riêng', () {
      for (final field in ['word', 'meaning', 'ipa', 'exampleEn', 'exampleVi']) {
        final v = _valid();
        v[field] = '   ';
        final e = _run(v);
        expect(e[field], isNotNull, reason: 'field $field');
      }
    });

    test('loại từ / CEFR rỗng → lỗi riêng', () {
      final v1 = _valid()..['partOfSpeech'] = '';
      expect(_run(v1)['partOfSpeech'], isNotNull);

      final v2 = _valid()..['cefrLevel'] = '';
      expect(_run(v2)['cefrLevel'], isNotNull);
    });

    test('loại từ / CEFR giá trị lạ → lỗi riêng (không crash)', () {
      final v1 = _valid()..['partOfSpeech'] = 'zzz';
      expect(_run(v1)['partOfSpeech'], isNotNull);

      final v2 = _valid()..['cefrLevel'] = 'C2';
      expect(_run(v2)['cefrLevel'], isNotNull);
    });
  });

  group('validateVocabForm — độ dài tối đa', () {
    test('word > 50 → lỗi', () {
      final v = _valid()..['word'] = 'a' * 51;
      expect(_run(v)['word'], isNotNull);
    });

    test('meaning > 100 → lỗi', () {
      final v = _valid()..['meaning'] = 'a' * 101;
      expect(_run(v)['meaning'], isNotNull);
    });

    test('ipa > 50 → lỗi', () {
      final v = _valid()..['ipa'] = 'a' * 51;
      expect(_run(v)['ipa'], isNotNull);
    });

    test('exampleEn > 200 → lỗi', () {
      final v = _valid()..['exampleEn'] = 'a' * 201;
      expect(_run(v)['exampleEn'], isNotNull);
    });

    test('exampleVi > 200 → lỗi', () {
      final v = _valid()..['exampleVi'] = 'a' * 201;
      expect(_run(v)['exampleVi'], isNotNull);
    });

    test('đúng bằng giới hạn → không lỗi', () {
      final v = _valid()
        ..['word'] = 'a' * 50
        ..['meaning'] = 'a' * 100
        ..['ipa'] = 'a' * 50
        ..['exampleEn'] = 'a' * 200
        ..['exampleVi'] = 'a' * 200;
      expect(_run(v), isEmpty);
    });
  });
}

