/// Chọn danh sách từ cho một phiên Luyện phát âm (thuần Dart).
///
/// Nguồn sự thật: plan v33 > pronunciation_flow.step1, stt_normalization.scope_limit.
library;

import 'dart:math' as math;

import '../../../core/constants/pronunciation_constants.dart';
import '../../../core/utils/normalize_text.dart';
import '../../learning/domain/word_progress.dart';
import '../../vocabulary/domain/vocabulary.dart';

/// Chọn từ cho phiên luyện phát âm.
///
/// - Chỉ từ ĐÃ HỌC (có [WordProgress]) VÀ còn hoạt động; bỏ qua bản ghi mồ
///   côi (từ không nằm trong [activeVocabularies]) — không crash.
/// - Loại từ/cụm có nhiều hơn [PronunciationConstants.maxPhraseWords] từ
///   (đếm token sau normalizeForScoring) — scope_limit của plan.
/// - Sắp tăng dần theo pronunciationBestScore; các từ CÙNG ĐIỂM được xáo
///   ngẫu nhiên bằng [random] (inject được để test xác định).
/// - Cắt tối đa [maxWords]. Không đủ từ → trả danh sách rỗng (không yêu cầu
///   tối thiểu như quiz).
List<Vocabulary> selectPronunciationWords({
  required List<WordProgress> progress,
  required List<Vocabulary> activeVocabularies,
  required math.Random random,
  int maxWords = PronunciationConstants.wordsPerSession,
}) {
  final maxPhraseWords = PronunciationConstants.maxPhraseWords;
  final vocabById = {for (final v in activeVocabularies) v.id: v};

  final learned = <(Vocabulary, WordProgress)>[];
  for (final p in progress) {
    final v = vocabById[p.wordId];
    // Bỏ qua bản ghi mồ côi (từ ẩn/xóa) và từ không hoạt động.
    if (v == null || !v.isActive) continue;
    final tokenCount = normalizeForScoring(v.word).split(' ').length;
    if (tokenCount > maxPhraseWords) continue;
    learned.add((v, p));
  }
  if (learned.isEmpty) return const [];

  // Sắp tăng dần theo pronunciationBestScore (nhóm cùng điểm giữ nguyên vị trí
  // tương đối — sẽ được xáo riêng ở bước dưới).
  learned.sort(
    (a, b) => a.$2.pronunciationBestScore.compareTo(b.$2.pronunciationBestScore),
  );

  // Xáo ngẫu nhiên TRONG TỪNG NHÓM CÙNG ĐIỂM.
  final ordered = <Vocabulary>[];
  var i = 0;
  while (i < learned.length) {
    var j = i + 1;
    while (j < learned.length &&
        learned[j].$2.pronunciationBestScore ==
            learned[i].$2.pronunciationBestScore) {
      j++;
    }
    final group = learned.sublist(i, j)..shuffle(random);
    ordered.addAll(group.map((e) => e.$1));
    i = j;
  }

  return ordered.take(maxWords).toList();
}
