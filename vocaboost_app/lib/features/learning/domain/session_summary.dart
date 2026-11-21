import '../../../core/constants/fsrs_constants.dart';

/// Tổng kết một phiên học (loại learn/review) — thuần Dart.
///
/// P8 sẽ dùng [StudySessionSink] để ghi vào `users/{uid}/sessions`.
class SessionSummary {
  SessionSummary({
    required this.startedAt,
    required this.finishedAt,
    required this.wordsStudied,
    required this.correctCount,
    required this.incorrectCount,
    required Map<int, int> ratingCounts,
  }) : _ratingCounts = Map.unmodifiable(ratingCounts);

  final DateTime startedAt;
  final DateTime finishedAt;
  final int wordsStudied;
  final int correctCount;
  final int incorrectCount;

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
        _mapsEqual(ratingCounts, other.ratingCounts);
  }

  @override
  int get hashCode => Object.hash(
        startedAt,
        finishedAt,
        wordsStudied,
        correctCount,
        incorrectCount,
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
      'incorrect: $incorrectCount)';
}
