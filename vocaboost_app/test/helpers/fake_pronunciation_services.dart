import 'dart:async';

import 'package:vocaboost_app/core/services/ml_kit_language_detection_service.dart';
import 'package:vocaboost_app/core/services/tts_service.dart';
import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_result.dart';
import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_service.dart';

/// Fake [MlKitLanguageDetectionService] — KHÔNG đụng plugin (P9-3a).
///
/// Lưu ý: `mlKitLanguageDetectionServiceProvider` có kiểu
/// [MlKitLanguageDetectionService] (lớp cụ thể) chứ không phải interface
/// [LanguageDetectionService], nên fake này **implements đúng lớp cụ thể** để
/// khớp `overrideWithValue`.
class FakeMlKitLanguageDetectionService implements MlKitLanguageDetectionService {
  FakeMlKitLanguageDetectionService({this.code = 'en', this.gate});

  String code;

  /// Cổng chờ (Completer) tùy chọn — mặc định null KHÔNG đổi hành vi; dùng để
  /// giữ pha evaluating trong test màn hình (P9-3b).
  Completer<String>? gate;
  Future<String> Function(String text)? onDetect;

  final List<String> calls = [];
  int disposeCalls = 0;

  @override
  Future<String> detectLanguageCode(String text) async {
    calls.add(text);
    final g = gate;
    if (g != null) return g.future;
    final handler = onDetect;
    if (handler != null) return handler(text);
    return code;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

/// Fake [TtsService] ghi nhận thứ tự sự kiện vào [events] chung.
class RecordingTtsService implements TtsService {
  RecordingTtsService(this.events);

  final List<String> events;
  int initializeCalls = 0;
  int stopCalls = 0;
  final List<String> spoken = [];

  @override
  Future<void> initialize() async => initializeCalls++;

  @override
  Future<void> speak(String text, {bool slow = false}) async {
    spoken.add(text);
    events.add('tts.speak');
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    events.add('tts.stop');
  }

  @override
  Future<void> dispose() async {}

  @override
  void onCompleted(void Function() callback) {}

  @override
  void onError(void Function(String message) callback) {}
}

/// Fake [SpeechRecognitionService] với cổng chờ [gate] để test hủy/đang nghe.
class GatedSpeechRecognitionService implements SpeechRecognitionService {
  GatedSpeechRecognitionService(this.events);

  final List<String> events;
  Completer<SpeechRecognitionOutcome>? gate;
  SpeechRecognitionOutcome? outcome;

  int listenOnceCalls = 0;
  int cancelCalls = 0;
  int disposeCalls = 0;

  @override
  Future<SpeechRecognitionOutcome> listenOnce() async {
    listenOnceCalls++;
    events.add('speech.listen');
    final g = gate;
    if (g != null) return g.future;
    return outcome ??
        const SpeechRecognitionOutcome.success(
          recognizedWords: 'banana',
          confidence: 0.9,
          hasConfidenceRating: true,
        );
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
    events.add('speech.cancel');
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}
