import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_attempt.dart';
import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_display.dart';

void main() {
  group('buildPronunciationDisplay', () {
    test('giống nhau → hai hàng khớp, không cờ sai, hasDifference=false', () {
      final a = scorePronunciationAttempt(target: 'banana', recognizedWords: 'banana');
      final d = buildPronunciationDisplay(a);

      expect(d.hasDifference, isFalse);
      expect(d.targetChars.map((c) => c.char).join(), 'banana');
      expect(d.targetChars.every((c) => !c.isWrong), isTrue);
      expect(d.recognizedChars.map((c) => c.char).join(), 'banana');
      expect(d.recognizedChars.every((c) => !c.isWrong), isTrue);
    });

    test('thừa ký tự (bananal vs banana) → hàng STT đánh dấu extra', () {
      final a = scorePronunciationAttempt(target: 'banana', recognizedWords: 'bananal');
      final d = buildPronunciationDisplay(a);

      expect(d.hasDifference, isTrue);
      expect(d.targetChars.map((c) => c.char).join(), 'banana');
      expect(d.targetChars.every((c) => !c.isWrong), isTrue);
      expect(d.recognizedChars.map((c) => c.char).join(), 'bananal');
      expect(d.recognizedChars.where((c) => c.isWrong).map((c) => c.char).toList(), ['l']);
    });

    test('thay ký tự (banane vs banana) → cả hai hàng đánh dấu substitute', () {
      final a = scorePronunciationAttempt(target: 'banana', recognizedWords: 'banane');
      final d = buildPronunciationDisplay(a);

      expect(d.targetChars.map((c) => c.char).join(), 'banana');
      expect(d.recognizedChars.map((c) => c.char).join(), 'banane');
      expect(d.targetChars.where((c) => c.isWrong).map((c) => c.char).toList(), ['a']);
      expect(
        d.recognizedChars.where((c) => c.isWrong).map((c) => c.char).toList(),
        ['e'],
      );
    });

    test('thiếu ký tự (banan vs banana) → hàng đích đánh dấu missing', () {
      final a = scorePronunciationAttempt(target: 'banana', recognizedWords: 'banan');
      final d = buildPronunciationDisplay(a);

      expect(d.targetChars.map((c) => c.char).join(), 'banana');
      expect(d.recognizedChars.map((c) => c.char).join(), 'banan');
      expect(d.targetChars.where((c) => c.isWrong).map((c) => c.char).toList(), ['a']);
      expect(d.recognizedChars.every((c) => !c.isWrong), isTrue);
    });

    test('rỗng → cả hai hàng rỗng, hasDifference=false', () {
      final a = scorePronunciationAttempt(target: '', recognizedWords: '');
      final d = buildPronunciationDisplay(a);

      expect(d.targetChars, isEmpty);
      expect(d.recognizedChars, isEmpty);
      expect(d.hasDifference, isFalse);
    });
  });
}
