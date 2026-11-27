import '../../../core/constants/fsrs_constants.dart';

/// Loại phiên học: learn (học từ mới), review (ôn tập) và
/// quiz (các chế độ kiểm tra P7b). Khi P8 ghi lên Firestore, `quiz` sẽ được
/// ánh xạ sang chuỗi 'review' (chỉ ghi chú — chưa làm ở P7b-1).
enum SessionType { learn, review, quiz }

/// Tổng kết một phiên học (loại learn/review/quiz) — thuần Dart.
///
/// P8 sẽ dùng [StudySessionSink] để ghi vào users/{uid}/sessions.
class SessionSummary {
  SessionSummary({
    required this.startedAt,
    required this.finishedAt,
    required this.wordsStudied,
    required this.correctCount,
    required this.incorrectCount,
    required Map<int, int> ratingCounts,
    this.sessionType = SessionType.learn,
    this.dueCorrectCount = 0,
    this.topicId,
    this.topicCompleted = false,
  }) : _ratingCounts = Map.unmodifiable(ratingCounts);

  final DateTime startedAt;
  final DateTime finishedAt;
  final int wordsStudied;
  final int correctCount;
  final int incorrectCount;
  final SessionType sessionType;

  /// Số câu ĐÚNG trên từ ĐÃ ĐẾN HẠN (chỉ dùng cho phiên `quiz`);
  /// các câu đúng trên từ chưa đến hạn không được tính XP.
  final int dueCorrectCount;

  /// Id chủ đề đang học (chỉ phiên `learn`); null nếu không áp dụng.
  final String? topicId;

  /// Cờ đánh dấu phiên này đã hoàn thành chủ đề (học nốt từ cuối).
  final bool topicCompleted;

  /// Số lượt theo từng rating 1–4.
  final Map<int, int> _ratingCounts;

  Map<int, int> get ratingCounts => _ratingCounts;

  /// Đúng = rating ≥ FsrsConstants.correctMinRating (Hard/Good/Easy).
  static bool isCorrect(int rating) =>
      rating >= FsrsConstants.correctMinRating;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SessionSummary &&
        startedAt == other.startedAt &&
        finishedAt == other.finishedAt &&
        wordsStudied == other.wordsStudied &&
        correctCount == other.correctCount &&
        incorrectCount == other.incorrectCount &&
        dueCorrectCount == other.dueCorrectCount &&
        topicId == other.topicId &&
        topicCompleted == other.topicCompleted &&
        sessionType == other.sessionType &&
        _mapsEqual(ratingCounts, other.ratingCounts);
  }

  @override
  int get hashCode => Object.hash(
        startedAt,
        finishedAt,
        wordsStudied,
        correctCount,
        incorrectCount,
        dueCorrectCount,
        topicId,
        topicCompleted,
        sessionType,
        Object.hashAllUnordered(
          ratingCounts.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );

  static bool _mapsEqual(Map<int, int> a, Map<int, int> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  String toString() =>
      'SessionSummary(wordsStudied: $wordsStudied, correct: $correctCount, '
      'incorrect: $incorrectCount, type: $sessionType, '
      'dueCorrectCount: $dueCorrectCount, topicId: $topicId, '
      'topicCompleted: $topicCompleted)';
}
