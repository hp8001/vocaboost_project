import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_xp.dart';

void main() {
  group('pronunciationXpForWord (bảng ca P9-4)', () {
    test('các trường hợp chuẩn (bảng ca)', () {
      expect(pronunciationXpForWord(previousBestScore: 0, sessionBestScore: 86), 8);
      expect(pronunciationXpForWord(previousBestScore: 0, sessionBestScore: 95), 15);
      expect(pronunciationXpForWord(previousBestScore: 75, sessionBestScore: 95), 7);
      expect(pronunciationXpForWord(previousBestScore: 86, sessionBestScore: 88), 0);
      expect(pronunciationXpForWord(previousBestScore: 95, sessionBestScore: 95), 0);
      expect(pronunciationXpForWord(previousBestScore: 100, sessionBestScore: 60), 0);
      expect(pronunciationXpForWord(previousBestScore: 0, sessionBestScore: 60), 0);
      expect(pronunciationXpForWord(previousBestScore: 60, sessionBestScore: 75), 8);
    });

    test('tối đa 15 và không bao giờ âm', () {
      expect(pronunciationXpForWord(previousBestScore: 0, sessionBestScore: 100), 15);
      expect(pronunciationXpForWord(previousBestScore: 75, sessionBestScore: 95), 7);
      expect(pronunciationXpForWord(previousBestScore: 90, sessionBestScore: 100), 0); // cùng mức excellent
      expect(pronunciationXpForWord(previousBestScore: -1, sessionBestScore: 95), 15);
      expect(pronunciationXpForWord(previousBestScore: 100, sessionBestScore: 0), 0);
    });
  });
}
