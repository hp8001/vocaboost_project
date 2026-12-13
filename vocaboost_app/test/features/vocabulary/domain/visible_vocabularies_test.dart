import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/vocabulary/domain/visible_vocabularies.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

Vocabulary _v(String id, String topicId, {bool isActive = true}) => Vocabulary(
      id: id,
      word: id,
      meaning: 'nghĩa',
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: isActive,
    );

void main() {
  group('visibleVocabularies', () {
    test('giữ từ active thuộc chủ đề visible', () {
      final result = visibleVocabularies(
        activeVocabs: [
          _v('w1', 'family'),
          _v('w2', 'travel'),
        ],
        activeTopicIds: {'family', 'travel'},
      );
      expect(result.map((v) => v.id).toList(), ['w1', 'w2']);
    });

    test('loại từ thuộc chủ đề ẩn', () {
      final result = visibleVocabularies(
        activeVocabs: [
          _v('w1', 'family'),
          _v('w2', 'travel'),
        ],
        activeTopicIds: {'family'},
      );
      expect(result.map((v) => v.id).toList(), ['w1']);
    });

    test('loại từ có topicId không tồn tại trong tập visible', () {
      final result = visibleVocabularies(
        activeVocabs: [_v('w1', 'ghost')],
        activeTopicIds: {'family'},
      );
      expect(result, isEmpty);
    });

    test('loại từ isActive=false dù chủ đề visible', () {
      final result = visibleVocabularies(
        activeVocabs: [_v('w1', 'family', isActive: false)],
        activeTopicIds: {'family'},
      );
      expect(result, isEmpty);
    });
  });
}
