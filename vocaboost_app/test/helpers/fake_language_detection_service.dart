import 'dart:async';

import 'package:vocaboost_app/core/services/language_detection_service.dart';

/// Fake [LanguageDetectionService] cho test Điền từ (P7b-2b).
///
/// Mặc định trả 'en'. Cho phép inject handler (`onDetect`) hoặc cổng Completer
/// (`gate`) để mô phỏng việc đang chờ nhận diện (test chống gửi đúp / hủy
/// controller trong lúc chờ).
class FakeLanguageDetectionService implements LanguageDetectionService {
  FakeLanguageDetectionService({this.onDetect});

  /// Nếu khác null, detect sẽ chờ completer này rồi mới trả về.
  Completer<String>? gate;

  /// Nếu khác null, detect sẽ gọi hàm này (thay kết quả mặc định 'en').
  Future<String> Function(String text)? onDetect;

  bool detectStarted = false;
  final List<String> calls = [];

  @override
  Future<String> detectLanguageCode(String text) async {
    calls.add(text);
    detectStarted = true;
    final g = gate;
    if (g != null) return g.future;
    final handler = onDetect;
    if (handler != null) return handler(text);
    return 'en';
  }
}
