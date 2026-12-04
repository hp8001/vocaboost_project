import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/pronunciation_constants.dart';
import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_gate.dart';

void main() {
  group('evaluateConfidenceGate', () {
    test('có rating, confidence thấp → rejectLowConfidence', () {
      expect(
        evaluateConfidenceGate(hasConfidenceRating: true, confidence: 0.5),
        ConfidenceGateResult.rejectLowConfidence,
      );
    });

    test('có rating, confidence cao → passWithRating', () {
      expect(
        evaluateConfidenceGate(hasConfidenceRating: true, confidence: 0.9),
        ConfidenceGateResult.passWithRating,
      );
    });

    test('biên confidence == ngưỡng mặc định → passWithRating', () {
      expect(
        evaluateConfidenceGate(
          hasConfidenceRating: true,
          confidence: PronunciationConstants.confidenceThreshold,
        ),
        ConfidenceGateResult.passWithRating,
      );
    });

    test('không rating, kể cả confidence 0.0 → passNoRating', () {
      expect(
        evaluateConfidenceGate(hasConfidenceRating: false, confidence: 0.0),
        ConfidenceGateResult.passNoRating,
      );
    });

    test('không rating, confidence thấp → vẫn passNoRating', () {
      expect(
        evaluateConfidenceGate(hasConfidenceRating: false, confidence: 0.1),
        ConfidenceGateResult.passNoRating,
      );
    });

    test('ngưỡng tùy chỉnh cao hơn → reject', () {
      expect(
        evaluateConfidenceGate(
          hasConfidenceRating: true,
          confidence: 0.8,
          threshold: 0.9,
        ),
        ConfidenceGateResult.rejectLowConfidence,
      );
    });

    test('ngưỡng tùy chỉnh thấp hơn → passWithRating', () {
      expect(
        evaluateConfidenceGate(
          hasConfidenceRating: true,
          confidence: 0.6,
          threshold: 0.5,
        ),
        ConfidenceGateResult.passWithRating,
      );
    });
  });

  group('evaluateLanguageGate', () {
    test("'en' → pass", () {
      expect(evaluateLanguageGate('en'), LanguageGateResult.pass);
    });

    test("'und' → passUndetermined (vẫn chấm)", () {
      expect(evaluateLanguageGate('und'), LanguageGateResult.passUndetermined);
    });

    test("'vi' → rejectNotEnglish", () {
      expect(evaluateLanguageGate('vi'), LanguageGateResult.rejectNotEnglish);
    });

    test("'fr' → rejectNotEnglish", () {
      expect(evaluateLanguageGate('fr'), LanguageGateResult.rejectNotEnglish);
    });
  });
}
