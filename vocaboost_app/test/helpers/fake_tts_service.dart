import 'package:vocaboost_app/core/services/tts_service.dart';

/// Fake [TtsService] cho widget test (không cần plugin).
///
/// Giữ nguyên danh sách [spoken] (test cũ không đổi); bổ sung [spokenSlow]
/// ghi song song cờ `slow` của từng lần gọi để test chế độ 'Nghe chậm' (L16).
/// [onStop] để mô phỏng engine bắn lỗi âm thanh ngay khi stop (kiểm tra cờ
/// chặn onError sau stop của màn L16).
class FakeTtsService implements TtsService {
  int initializeCalls = 0;
  int stopCalls = 0;
  final List<String> spoken = [];
  final List<bool> spokenSlow = [];
  void Function()? onCompletedCallback;
  void Function(String)? onErrorCallback;
  Future<void> Function()? onStop;

  @override
  Future<void> initialize() async => initializeCalls++;

  @override
  Future<void> speak(String text, {bool slow = false}) async {
    spoken.add(text);
    spokenSlow.add(slow);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    final hook = onStop;
    if (hook != null) await hook();
  }

  @override
  Future<void> dispose() async {}

  @override
  void onCompleted(void Function() callback) => onCompletedCallback = callback;

  @override
  void onError(void Function(String message) callback) => onErrorCallback = callback;
}
