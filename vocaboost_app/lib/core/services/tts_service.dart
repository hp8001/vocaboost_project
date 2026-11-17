/// Service phát âm mẫu (Text-to-Speech) dùng chung cho các màn hình cần
/// nghe từ tiếng Anh (VocabDetail, sau này Pronunciation/Listening).
///
/// Interface thuần — cài đặt thật (`flutter_tts`) nằm ở tầng data
/// (`FlutterTtsService`). Tách interface giúp widget test có thể thay
/// bằng fake mà không cần plugin.
abstract interface class TtsService {
  /// Khởi tạo an toàn: set giọng en-US + đăng ký handler hoàn tất/lỗi.
  /// Gọi nhiều lần chỉ khởi tạo một lần.
  Future<void> initialize();

  /// Phát âm [text] bằng giọng mặc định en-US.
  Future<void> speak(String text);

  /// Dừng phát âm đang chạy (nếu có).
  Future<void> stop();

  /// Dừng và giải phóng tài nguyên — gọi khi rời màn hình.
  Future<void> dispose();

  /// Đăng ký callback khi phát xong (hoặc bị hủy/dừng).
  void onCompleted(void Function() callback);

  /// Đăng ký callback khi gặp lỗi phát âm.
  void onError(void Function(String message) callback);
}
