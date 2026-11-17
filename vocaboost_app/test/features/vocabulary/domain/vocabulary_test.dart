import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

void main() {
  const vocabulary = Vocabulary(
    id: 'v1',
    word: 'family',
    meaning: 'gia đình',
    ipa: '/ˈfæmɪli/',
    exampleEn: 'My family is large.',
    exampleVi: 'Gia đình tôi đông người.',
    topicId: 'family',
    partOfSpeech: 'n',
    cefrLevel: 'A1',
    isActive: true,
  );

  Map<String, dynamic> vocabularyMap() => <String, dynamic>{
        'id': 'v1',
        'word': 'family',
        'meaning': 'gia đình',
        'ipa': '/ˈfæmɪli/',
        'exampleEn': 'My family is large.',
        'exampleVi': 'Gia đình tôi đông người.',
        'topicId': 'family',
        'partOfSpeech': 'n',
        'cefr_level': 'A1',
        'isActive': true,
      };

  group('Vocabulary', () {
    test('round-trip toMap → fromMap giữ nguyên instance', () {
      expect(Vocabulary.fromMap(vocabulary.toMap()), vocabulary);
    });

    test('fromMap → toMap ổn định (cefr_level giữ nguyên dạng)', () {
      final map = vocabularyMap();
      expect(Vocabulary.fromMap(map).toMap(), map);
      expect(Vocabulary.fromMap(map).toMap()['cefr_level'], 'A1');
    });

    test('thiếu field bắt buộc ném FormatException', () {
      expect(
        () => Vocabulary.fromMap({...vocabularyMap()..remove('word')}),
        throwsFormatException,
      );
    });
  });
}
