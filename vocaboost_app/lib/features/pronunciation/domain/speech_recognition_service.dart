/// Service nhận dạng giọng nói (STT) cho Luyện phát âm (P9-2).
///
/// Interface thuần Dart — cài đặt thật (speech_to_text) nằm ở tầng data
/// (`SpeechToTextService`). Tách interface giúp test/controller có thể thay
/// bằng fake mà không cần plugin (xem
/// test/helpers/fake_speech_recognition_service.dart).
library;

import 'speech_recognition_result.dart';

abstract interface class SpeechRecognitionService {
  /// Nghe MỘT lượt và trả về kết quả nhận dạng hoặc lỗi (xem
  /// [SpeechRecognitionOutcome]).
  ///
  /// Chỉ bắt đầu lượt nghe nếu không có lượt nào đang chờ; nếu đang nghe dở,
  /// trả về [SpeechRecognitionOutcome.failure] mà không bắt đầu lượt mới.
  Future<SpeechRecognitionOutcome> listenOnce();

  /// Hủy lượt nghe đang chờ (nếu có): lượt đang chờ được hoàn tất bằng
  /// [SpeechRecognitionOutcome.noSpeech].
  Future<void> cancel();

  /// Hủy lượt đang chờ và giải phóng tài nguyên (gọi khi rời màn hình).
  Future<void> dispose();
}
