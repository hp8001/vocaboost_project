/// Hằng số cấu hình các chế độ kiểm tra (P7b).
abstract final class QuizConstants {
  QuizConstants._();

  /// Số câu tối đa trong một phiên kiểm tra.
  static const int maxQuestionsPerSession = 10;

  /// Số từ đã học tối thiểu để bắt đầu một phiên kiểm tra
  /// (dưới ngưỡng này → trạng thái Empty).
  static const int minLearnedWordsForQuiz = 4;

  /// Số đáp án nhiễu của câu Trắc nghiệm (tổng 4 đáp án).
  static const int distractorCount = 3;

  /// Ánh xạ đúng → rating FSRS ở chế độ Multiple Choice: Good (3).
  /// (Quyết định P2 sau entry 38: mọi câu trả lời đúng → Good(3);
  /// chính sách cũ Hard(2) làm difficulty leo dần và gắn isWeak sai cho
  /// người luôn trả lời đúng khi chỉ làm Trắc nghiệm.)
  static const int mcCorrectRating = 3;

  /// Ánh xạ đúng → rating FSRS ở chế độ Fill/Listening: Good (3).
  /// (Quyết định P2 sau entry 38: mọi câu trả lời đúng → Good(3).)
  static const int fillListenCorrectRating = 3;

  /// Ánh xạ sai → rating FSRS ở mọi chế độ: Again (1).
  static const int wrongRating = 1;
}
