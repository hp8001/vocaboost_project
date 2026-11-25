/// Hằng số tốc độ đọc của flutter_tts 4.2.5 (P7b-3).
///
/// Nguồn gốc giá trị (đã đọc README + mã nguồn plugin 4.2.5):
/// - API `setSpeechRate(double)` nhận 0.0 (chậm nhất) → 1.0 (nhanh nhất)
///   (README mục Usage; lib/flutter_tts.dart).
/// - `normalSpeechRate = 0.5` = giá trị mặc định của plugin trên cả hai nền:
///   * iOS: `rate` khởi tạo bằng `AVSpeechUtteranceDefaultSpeechRate` (≈0.5)
///     và `getSpeechRateValidRange` trả `normal = AVSpeechUtteranceDefaultSpeechRate`
///     (SwiftFlutterTtsPlugin.swift).
///   * Android: plugin map Flutter 0.5 → native 1.0 (tốc độ bình thường của
///     TextToSpeech) — `setSpeechRate(rate * 2.0)` (FlutterTtsPlugin.kt).
/// - `slowSpeechRate = 0.35` ≈ 70% tốc độ thường, trong khoảng hợp lệ (0.0–1.0;
///   valid range Android min 0 / max 1.5). Đây là lựa chọn của dự án — cần tinh
///   chỉnh bằng thử nghiệm trên máy thật.
abstract final class TtsConstants {
  TtsConstants._();

  /// Tốc độ đọc bình thường (0.5 = mặc định của plugin trên cả Android/iOS).
  static const double normalSpeechRate = 0.5;

  /// Tốc độ đọc chậm cho chế độ 'Nghe chậm' (≈70% bình thường).
  static const double slowSpeechRate = 0.35;
}
