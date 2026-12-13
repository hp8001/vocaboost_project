import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/admin/domain/part_of_speech_labels.dart';

void main() {
  group('partOfSpeechLabels', () {
    test('đủ 4 mã hợp lệ với nhãn tiếng Việt', () {
      expect(partOfSpeechLabels['n'], 'danh từ');
      expect(partOfSpeechLabels['v'], 'động từ');
      expect(partOfSpeechLabels['adj'], 'tính từ');
      expect(partOfSpeechLabels['adv'], 'trạng từ');
      expect(partOfSpeechLabels, hasLength(4));
    });

    test('mã lạ → không có nhãn', () {
      expect(partOfSpeechLabels.containsKey('x'), isFalse);
      expect(partOfSpeechLabels.containsKey('N'), isFalse);
    });
  });

  group('cefrLevels', () {
    test('đúng A1/A2/B1', () {
      expect(cefrLevels, ['A1', 'A2', 'B1']);
    });
  });
}
