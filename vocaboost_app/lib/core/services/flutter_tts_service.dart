import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_tts/flutter_tts.dart';

import '../constants/tts_constants.dart';
import 'tts_service.dart';

/// Cài đặt [TtsService] dùng plugin `flutter_tts` (4.2.5).
///
/// Tất cả lời gọi tới platform channel đều bọc try/catch để không crash
/// app khi plugin chưa sẵn sàng (ví dụ trong môi trường test).
class FlutterTtsService implements TtsService {
  FlutterTtsService({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _initialized = false;

  /// Ghi nhận đã từng phát chậm — để lần phát thường ĐẦU TIÊN sau một lần
  /// phát chậm đặt lại tốc độ về normal. Các lần phát thường khác KHÔNG gọi
  /// `setSpeechRate` (giữ hành vi cũ: tôn trọng tốc độ đọc người dùng đặt
  /// trong hệ thống — nhất là Android Settings > Accessibility > Text-to-speech).
  bool _hasPlayedSlow = false;

  void Function()? _onCompleted;
  void Function(String)? _onError;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    // Đăng ký handler trước (best-effort), sau đó set giọng en-US.
    try {
      _tts.setCompletionHandler(() => _onCompleted?.call());
    } catch (e) {
      if (kDebugMode) debugPrint('FlutterTtsService completion handler: $e');
    }
    try {
      _tts.setErrorHandler((msg) => _onError?.call(msg));
    } catch (e) {
      if (kDebugMode) debugPrint('FlutterTtsService error handler: $e');
    }
    try {
      await _tts.setLanguage('en-US');
    } catch (e) {
      if (kDebugMode) debugPrint('FlutterTtsService setLanguage: $e');
    }
    _initialized = true;
  }

  @override
  void onCompleted(void Function() callback) => _onCompleted = callback;

  @override
  void onError(void Function(String message) callback) => _onError = callback;

  @override
  Future<void> speak(String text, {bool slow = false}) async {
    await initialize();
    if (!_initialized) return;
    try {
      if (slow) {
        // Mỗi lần phát chậm: luôn đặt lại tốc độ chậm.
        await _tts.setSpeechRate(TtsConstants.slowSpeechRate);
        _hasPlayedSlow = true;
      } else if (_hasPlayedSlow) {
        // Lần phát thường đầu tiên sau một lần phát chậm → đặt lại normal.
        await _tts.setSpeechRate(TtsConstants.normalSpeechRate);
        _hasPlayedSlow = false;
      }
      // slow=false & chưa từng phát chậm → không gọi setSpeechRate (hành vi cũ).
      await _tts.speak(text);
    } catch (e) {
      if (kDebugMode) debugPrint('FlutterTtsService.speak failed: $e');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {
      // Bỏ qua — dừng khi plugin chưa sẵn sàng là bình thường.
    }
  }

  @override
  Future<void> dispose() => stop();
}
