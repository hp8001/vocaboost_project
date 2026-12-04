/// Dựng dữ liệu hiển thị kết quả chấm phát âm (thuần Dart).
///
/// Nguồn sự thật: plan v33 > pronunciation_flow.step10 (highlight).
/// Highlight mang ký tự của TỪ ĐÍCH cho match/substitute/missing và của STT
/// cho extra, nên hàng "Hệ thống nghe được" được dựng bằng cách đi theo thứ tự
/// highlight và lấy ký tự từ recognizedText (match/substitute/extra tiêu thụ một
/// ký tự STT, missing không tiêu thụ).
library;

import 'pronunciation_attempt.dart';
import 'pronunciation_highlight.dart';

/// Một ký tự trong một hàng hiển thị kết quả.
class PronunciationCharDisplay {
  const PronunciationCharDisplay({required this.char, required this.isWrong});

  /// Ký tự hiển thị.
  final String char;

  /// true nếu ký tự bị đánh dấu là sai:
  /// - Hàng "Từ chuẩn": substitute và missing.
  /// - Hàng "Hệ thống nghe được": substitute và extra.
  final bool isWrong;
}

/// Hai hàng ký tự cho một lượt chấm phát âm.
class PronunciationDisplay {
  const PronunciationDisplay({
    required this.targetChars,
    required this.recognizedChars,
    required this.hasDifference,
  });

  /// Hàng "Từ chuẩn" (targetText).
  final List<PronunciationCharDisplay> targetChars;

  /// Hàng "Hệ thống nghe được" (recognizedText).
  final List<PronunciationCharDisplay> recognizedChars;

  /// true khi recognizedText khác targetText (hiện biểu tượng cảnh báo; ngược
  /// lại hiện tick).
  final bool hasDifference;
}

/// Dựng [PronunciationDisplay] từ một [ScoredAttempt].
PronunciationDisplay buildPronunciationDisplay(ScoredAttempt attempt) {
  final target = <PronunciationCharDisplay>[];
  final recognized = <PronunciationCharDisplay>[];
  var sttIndex = 0;
  for (final h in attempt.highlights) {
    switch (h.kind) {
      case CharHighlightKind.match:
        target.add(PronunciationCharDisplay(char: h.char, isWrong: false));
        recognized.add(PronunciationCharDisplay(
          char: attempt.recognizedText[sttIndex],
          isWrong: false,
        ));
        sttIndex++;
      case CharHighlightKind.substitute:
        target.add(PronunciationCharDisplay(char: h.char, isWrong: true));
        recognized.add(PronunciationCharDisplay(
          char: attempt.recognizedText[sttIndex],
          isWrong: true,
        ));
        sttIndex++;
      case CharHighlightKind.missing:
        // Chỉ xuất hiện ở hàng đích; không tiêu thụ ký tự STT.
        target.add(PronunciationCharDisplay(char: h.char, isWrong: true));
      case CharHighlightKind.extra:
        // Chỉ xuất hiện ở hàng STT; tiêu thụ ký tự STT.
        recognized.add(PronunciationCharDisplay(
          char: attempt.recognizedText[sttIndex],
          isWrong: true,
        ));
        sttIndex++;
    }
  }
  return PronunciationDisplay(
    targetChars: target,
    recognizedChars: recognized,
    hasDifference: attempt.recognizedText != attempt.targetText,
  );
}
