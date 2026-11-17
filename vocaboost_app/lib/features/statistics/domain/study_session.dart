/// Model phiên học — collection con `users/{uid}/sessions/{sessionId}`.
///
/// Domain thuần Dart: không import Firebase/Flutter.
/// Lưu ý: `sessionId` (id tài liệu) và `uid` không nằm trong document,
/// suy ra từ đường dẫn và do lớp data truyền khi đọc/ghi.
class StudySession {
  StudySession({
    required DateTime date,
    required this.wordsStudied,
    required this.correctCount,
    required this.incorrectCount,
    required this.xpEarned,
    required this.durationSeconds,
    required this.sessionType,
  }) : date = date.toUtc();

  final DateTime date;
  final int wordsStudied;
  final int correctCount;
  final int incorrectCount;

  /// XP từ từ vựng của phiên (0..wordsStudied × 15), chưa gồm điểm thưởng.
  final int xpEarned;

  final int durationSeconds;

  /// `learn` | `review` | `pronunciation`.
  final String sessionType;

  factory StudySession.fromMap(Map<String, dynamic> map) {
    return StudySession(
      date: _require<DateTime>(map, 'date').toUtc(),
      wordsStudied: _require<int>(map, 'wordsStudied'),
      correctCount: _require<int>(map, 'correctCount'),
      incorrectCount: _require<int>(map, 'incorrectCount'),
      xpEarned: _require<int>(map, 'xpEarned'),
      durationSeconds: _require<int>(map, 'durationSeconds'),
      sessionType: _require<String>(map, 'sessionType'),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'date': date,
      'wordsStudied': wordsStudied,
      'correctCount': correctCount,
      'incorrectCount': incorrectCount,
      'xpEarned': xpEarned,
      'durationSeconds': durationSeconds,
      'sessionType': sessionType,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is StudySession &&
            date == other.date &&
            wordsStudied == other.wordsStudied &&
            correctCount == other.correctCount &&
            incorrectCount == other.incorrectCount &&
            xpEarned == other.xpEarned &&
            durationSeconds == other.durationSeconds &&
            sessionType == other.sessionType;
  }

  @override
  int get hashCode => Object.hash(
        date,
        wordsStudied,
        correctCount,
        incorrectCount,
        xpEarned,
        durationSeconds,
        sessionType,
      );

  @override
  String toString() => 'StudySession(date: $date, sessionType: $sessionType)';
}

T _require<T>(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    throw FormatException('Thiếu field bắt buộc "$key".');
  }
  return value as T;
}
