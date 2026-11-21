import 'package:vocaboost_app/core/services/tts_service.dart';

/// Fake [TtsService] cho widget test (không cần plugin).
class FakeTtsService implements TtsService {
  int initializeCalls = 0;
  int stopCalls = 0;
  final List<String> spoken = [];
  void Function()? onCompletedCallback;
  void Function(String)? onErrorCallback;

  @override
  Future<void> initialize() async => initializeCalls++;

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<void> dispose() async {}

  @override
  void onCompleted(void Function() callback) => onCompletedCallback = callback;

  @override
  void onError(void Function(String message) callback) => onErrorCallback = callback;
}
