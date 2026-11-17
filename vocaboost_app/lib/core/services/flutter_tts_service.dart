import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_tts/flutter_tts.dart';

import 'tts_service.dart';

/// Cài đặt [TtsService] dùng plugin `flutter_tts` (4.2.5).
///
/// Tất cả lời gọi tới platform channel đều bọc try/catch để không crash
/// app khi plugin chưa sẵn sàng (ví dụ trong môi trường test).
class FlutterTtsService implements TtsService {
  FlutterTtsService({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _initialized = false;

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
  Future<void> speak(String text) async {
    await initialize();
    if (!_initialized) return;
    try {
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
