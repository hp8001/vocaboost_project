/// Kết quả của một lượt nhận dạng giọng nói (P9-2).
///
/// Nguồn sự thật: docs/master_plan_v33.json > pronunciation_flow.step2–5,
/// stt_normalization.confidence_check; quy ước "không có confidence" của
/// speech_to_text 7.5.0 (SpeechRecognitionWords.missingConfidence == -1).
library;

import 'speech_recognition_service.dart';

/// Kết quả một lượt [SpeechRecognitionService.listenOnce].
///
/// Bất biến. Định nghĩa ở tầng domain thuần Dart (không import Flutter/plugin)
/// để unit test không cần nền tảng.
sealed class SpeechRecognitionOutcome {
  const SpeechRecognitionOutcome();

  /// Có chữ được nhận diện (kết quả thành công).
  ///
  /// [confidence] là `null` khi thiết bị/engine KHÔNG cung cấp rating
  /// ([hasConfidenceRating] == false) — không lưu giá trị -1 của plugin.
  /// Controller P9-3 sẽ truyền `confidence ?? 0` vào [evaluateConfidenceGate]
  /// (gate bỏ qua giá trị này khi không có rating).
  const factory SpeechRecognitionOutcome.success({
    required String recognizedWords,
    double? confidence,
    required bool hasConfidenceRating,
  }) = SpeechRecognitionSuccess;

  /// Không nghe thấy lời nói (chuỗi rỗng/blank hoặc engine báo no_speech /
  /// no_match / timed_out).
  const factory SpeechRecognitionOutcome.noSpeech() = NoSpeechOutcome;

  /// Người dùng từ chối quyền micro.
  const factory SpeechRecognitionOutcome.permissionDenied() =
      PermissionDeniedOutcome;

  /// Dịch vụ nhận dạng giọng nói không khả dụng trên thiết bị (không cài,
  /// không phản hồi, hoặc hết thời gian chờ).
  ///
  /// [detail] là mô tả kỹ thuật (bước nào hết giờ / không phản hồi) — chỉ dùng
  /// cho log/màn hình DEBUG, không hiển thị cho người dùng bản release.
  const factory SpeechRecognitionOutcome.unavailable({String? detail}) =
      UnavailableOutcome;

  /// Engine không có locale tiếng Anh Mỹ (en_US) — tuyệt đối không tự rơi về
  /// locale mặc định của máy.
  const factory SpeechRecognitionOutcome.localeUnavailable() =
      LocaleUnavailableOutcome;

  /// Lỗi khác: [message] chứa mã lỗi/chi tiết.
  const factory SpeechRecognitionOutcome.failure(String message) =
      FailureOutcome;
}

final class SpeechRecognitionSuccess extends SpeechRecognitionOutcome {
  const SpeechRecognitionSuccess({
    required this.recognizedWords,
    this.confidence,
    required this.hasConfidenceRating,
  });

  final String recognizedWords;
  final double? confidence;
  final bool hasConfidenceRating;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SpeechRecognitionSuccess &&
          other.recognizedWords == recognizedWords &&
          other.confidence == confidence &&
          other.hasConfidenceRating == hasConfidenceRating;

  @override
  int get hashCode =>
      Object.hash(recognizedWords, confidence, hasConfidenceRating);
}

final class NoSpeechOutcome extends SpeechRecognitionOutcome {
  const NoSpeechOutcome();
}

final class PermissionDeniedOutcome extends SpeechRecognitionOutcome {
  const PermissionDeniedOutcome();
}

final class UnavailableOutcome extends SpeechRecognitionOutcome {
  const UnavailableOutcome({this.detail});

  final String? detail;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UnavailableOutcome && other.detail == detail;

  @override
  int get hashCode => detail.hashCode;
}

final class LocaleUnavailableOutcome extends SpeechRecognitionOutcome {
  const LocaleUnavailableOutcome();
}

final class FailureOutcome extends SpeechRecognitionOutcome {
  const FailureOutcome(this.message);

  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FailureOutcome && other.message == message;

  @override
  int get hashCode => message.hashCode;
}
