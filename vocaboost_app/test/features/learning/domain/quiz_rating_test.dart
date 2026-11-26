import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/quiz_constants.dart';
import 'package:vocaboost_app/features/learning/domain/quiz_engine.dart';

/// P7b-1: chấm đúng/sai + ánh xạ rating FSRS (logic thuần, không cần Firebase).
void main() {
  group('QuizEngine.decideReview', () {
    test('MC đúng + đến hạn → rating Good (3) và có applyFsrs', () {
      final d = QuizEngine.decideReview(
        isCorrect: true,
        isDue: true,
        mode: QuizMode.multipleChoice,
      );
      expect(d.rating, QuizConstants.mcCorrectRating);
      expect(d.rating, 3);
      expect(d.applyFsrs, isTrue);
    });

    test('MC đúng + chưa đến hạn → rating Good (3) nhưng KHÔNG applyFsrs', () {
      final d = QuizEngine.decideReview(
        isCorrect: true,
        isDue: false,
        mode: QuizMode.multipleChoice,
      );
      expect(d.rating, 3);
      expect(d.applyFsrs, isFalse);
    });

    test('Sai (kể cả chưa đến hạn) → luôn Again (1) và luôn applyFsrs', () {
      final due = QuizEngine.decideReview(
        isCorrect: false,
        isDue: true,
        mode: QuizMode.multipleChoice,
      );
      final notDue = QuizEngine.decideReview(
        isCorrect: false,
        isDue: false,
        mode: QuizMode.multipleChoice,
      );
      expect(due.rating, QuizConstants.wrongRating);
      expect(due.rating, 1);
      expect(due.applyFsrs, isTrue);
      expect(notDue.rating, 1);
      expect(notDue.applyFsrs, isTrue);
    });

    test('Fill/Listening đúng → Good (3) (chuẩn bị lát sau)', () {
      final fill = QuizEngine.decideReview(
        isCorrect: true,
        isDue: true,
        mode: QuizMode.fillBlank,
      );
      final listen = QuizEngine.decideReview(
        isCorrect: true,
        isDue: true,
        mode: QuizMode.listening,
      );
      expect(fill.rating, QuizConstants.fillListenCorrectRating);
      expect(fill.rating, 3);
      expect(listen.rating, 3);
    });

    test('Fill/Listening sai → luôn Again (1) và luôn applyFsrs', () {
      final fill = QuizEngine.decideReview(
        isCorrect: false,
        isDue: false,
        mode: QuizMode.fillBlank,
      );
      final listen = QuizEngine.decideReview(
        isCorrect: false,
        isDue: false,
        mode: QuizMode.listening,
      );
      expect(fill.rating, QuizConstants.wrongRating);
      expect(fill.rating, 1);
      expect(fill.applyFsrs, isTrue);
      expect(listen.rating, 1);
      expect(listen.applyFsrs, isTrue);
    });

    test('Fill/Listening đúng + chưa đến hạn → KHÔNG applyFsrs', () {
      final fill = QuizEngine.decideReview(
        isCorrect: true,
        isDue: false,
        mode: QuizMode.fillBlank,
      );
      final listen = QuizEngine.decideReview(
        isCorrect: true,
        isDue: false,
        mode: QuizMode.listening,
      );
      expect(fill.rating, QuizConstants.fillListenCorrectRating);
      expect(fill.rating, 3);
      expect(fill.applyFsrs, isFalse);
      expect(listen.rating, 3);
      expect(listen.applyFsrs, isFalse);
    });
  });
}
