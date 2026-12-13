import '../../learning/domain/word_progress.dart';
import '../../vocabulary/domain/topic.dart';
import '../../vocabulary/domain/visible_vocabularies.dart';
import '../../vocabulary/domain/vocabulary.dart';

/// Kết quả tính mục tiêu dự báo (targetWords / learnedWords).
class StudyTargetProgress {
  const StudyTargetProgress({required this.targetWords, required this.learnedWords});

  /// Số từ active thuộc chủ đề active.
  final int targetWords;

  /// Số WordProgress thuộc đúng tập từ đó (luôn ≤ targetWords).
  final int learnedWords;
}

/// Tính (target, learned) DÙNG CHUNG cho Home (P10-3b) và màn Thống kê (P10-2)
/// để hai màn hiển thị cùng một con số.
///
/// - `targetWords` = số từ active (`isActive == true`) thuộc chủ đề active
///   (`activeTopics`).
/// - `learnedWords` = số WordProgress có `wordId` thuộc ĐÚNG tập từ đó
///   (tiến độ mồ côi của từ đã bị ẩn/xóa không được tính).
StudyTargetProgress computeStudyTargetProgress({
  required List<WordProgress> progress,
  required List<Vocabulary> activeVocabs,
  required List<Topic> activeTopics,
}) {
  final activeTopicIds = {for (final t in activeTopics) t.id};
  final activeWords = visibleVocabularies(
    activeVocabs: activeVocabs,
    activeTopicIds: activeTopicIds,
  );
  final activeWordIds = {for (final v in activeWords) v.id};
  return StudyTargetProgress(
    targetWords: activeWords.length,
    learnedWords: progress.where((p) => activeWordIds.contains(p.wordId)).length,
  );
}
