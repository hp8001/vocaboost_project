/// Model tiến độ học một từ — collection con `users/{uid}/word_progress/{wordId}`.
///
/// Domain thuần Dart: không import Firebase/Flutter.
/// Lưu ý: `uid` không nằm trong document, suy ra từ đường dẫn
/// và do lớp data truyền khi đọc/ghi.
class WordProgress {
  WordProgress({
    required this.wordId,
    required this.topicId,
    required this.stability,
    required this.difficulty,
    required DateTime nextReviewDate,
    DateTime? lastReviewDate,
    required this.totalReviews,
    required this.correctReviews,
    required this.state,
    required this.lastRating,
    required this.pronunciationBestScore,
    required this.isWeak,
    this.lastPronunciationConfidence,
  })  : nextReviewDate = nextReviewDate.toUtc(),
        lastReviewDate = lastReviewDate?.toUtc();

  /// FK → `vocabularies.id`; đồng thời là id tài liệu.
  final String wordId;

  /// FK → `topics.id`.
  final String topicId;

  /// FSRS S.
  final double stability;

  /// FSRS D, trong khoảng 1.0–10.0.
  final double difficulty;

  final DateTime nextReviewDate;
  final DateTime? lastReviewDate;
  final int totalReviews;
  final int correctReviews;

  /// `new` | `learning` | `review` | `relearning`.
  final String state;

  /// Rating lần ôn gần nhất, 1–4.
  final int lastRating;

  /// Điểm phát âm tốt nhất, 0–100.
  final double pronunciationBestScore;

  /// Auto: `true` khi difficulty > 7.0 sau 3+ reviews.
  final bool isWeak;

  /// Độ tin cậy STT của lượt chấm phát âm gần nhất (0.0–1.0).
  /// Null nếu thiết bị không hỗ trợ `hasConfidenceRating`.
  final double? lastPronunciationConfidence;

  factory WordProgress.fromMap(Map<String, dynamic> map) {
    return WordProgress(
      wordId: _require<String>(map, 'wordId'),
      topicId: _require<String>(map, 'topicId'),
      stability: _require<num>(map, 'stability').toDouble(),
      difficulty: _require<num>(map, 'difficulty').toDouble(),
      nextReviewDate: _require<DateTime>(map, 'nextReviewDate').toUtc(),
      lastReviewDate: (map['lastReviewDate'] as DateTime?)?.toUtc(),
      totalReviews: _require<int>(map, 'totalReviews'),
      correctReviews: _require<int>(map, 'correctReviews'),
      state: _require<String>(map, 'state'),
      lastRating: _require<int>(map, 'lastRating'),
      pronunciationBestScore: _require<num>(map, 'pronunciationBestScore').toDouble(),
      isWeak: _require<bool>(map, 'isWeak'),
      lastPronunciationConfidence: (map['lastPronunciationConfidence'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'wordId': wordId,
      'topicId': topicId,
      'stability': stability,
      'difficulty': difficulty,
      'nextReviewDate': nextReviewDate,
      'lastReviewDate': lastReviewDate,
      'totalReviews': totalReviews,
      'correctReviews': correctReviews,
      'state': state,
      'lastRating': lastRating,
      'pronunciationBestScore': pronunciationBestScore,
      'isWeak': isWeak,
      'lastPronunciationConfidence': lastPronunciationConfidence,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is WordProgress &&
            wordId == other.wordId &&
            topicId == other.topicId &&
            stability == other.stability &&
            difficulty == other.difficulty &&
            nextReviewDate == other.nextReviewDate &&
            lastReviewDate == other.lastReviewDate &&
            totalReviews == other.totalReviews &&
            correctReviews == other.correctReviews &&
            state == other.state &&
            lastRating == other.lastRating &&
            pronunciationBestScore == other.pronunciationBestScore &&
            isWeak == other.isWeak &&
            lastPronunciationConfidence == other.lastPronunciationConfidence;
  }

  @override
  int get hashCode => Object.hash(
        wordId,
        topicId,
        stability,
        difficulty,
        nextReviewDate,
        lastReviewDate,
        totalReviews,
        correctReviews,
        state,
        lastRating,
        pronunciationBestScore,
        isWeak,
        lastPronunciationConfidence,
      );

  @override
  String toString() =>
      'WordProgress(wordId: $wordId, state: $state, difficulty: $difficulty)';
}

T _require<T>(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    throw FormatException('Thiếu field bắt buộc "$key".');
  }
  return value as T;
}
