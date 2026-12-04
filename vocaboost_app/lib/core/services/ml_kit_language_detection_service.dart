import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_language_id/google_mlkit_language_id.dart';

import '../constants/pronunciation_constants.dart';
import 'language_detection_service.dart';

/// Cài đặt [LanguageDetectionService] bằng Google ML Kit Language Identification
/// (google_mlkit_language_id 1.0.3).
///
/// - Trả mã ngôn ngữ như plugin ('und' khi không xác định).
/// - Chuỗi rỗng/blank → 'und' mà KHÔNG gọi plugin.
/// - Plugin ném lỗi → bắt, ghi debugPrint (chỉ kDebugMode), trả 'und'.
class MlKitLanguageDetectionService implements LanguageDetectionService {
  MlKitLanguageDetectionService({LanguageIdentifier? identifier})
      : _identifier = identifier ??
            LanguageIdentifier(
              confidenceThreshold: PronunciationConstants.languageIdConfidenceThreshold,
            );

  final LanguageIdentifier _identifier;

  @override
  Future<String> detectLanguageCode(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 'und';
    try {
      return await _identifier.identifyLanguage(trimmed);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('MlKitLanguageDetectionService.detectLanguageCode failed: $e');
      }
      return 'und';
    }
  }

  /// Giải phóng tài nguyên native của LanguageIdentifier — gọi khi provider dispose.
  Future<void> dispose() async {
    try {
      await _identifier.close();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('MlKitLanguageDetectionService.close failed: $e');
      }
    }
  }
}

/// Provider Riverpod MỚI cho ML Kit — KHÔNG ghi đè [languageDetectionServiceProvider]
/// (màn quiz đang dùng Heuristic qua provider đó; giữ nguyên hành vi).
final mlKitLanguageDetectionServiceProvider =
    Provider<MlKitLanguageDetectionService>(
  (ref) {
    final service = MlKitLanguageDetectionService();
    ref.onDispose(() => unawaited(service.dispose()));
    return service;
  },
);
