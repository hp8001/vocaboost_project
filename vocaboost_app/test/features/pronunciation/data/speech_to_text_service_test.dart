import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/pronunciation/data/speech_to_text_service.dart';
import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_result.dart';

void main() {
  group('mapSpeechResultToOutcome', () {
    test('có chữ + confidence cao → Success giữ nguyên words/confidence/rating',
        () {
      final outcome = mapSpeechResultToOutcome('hello world', 0.93, true);
      expect(outcome, isA<SpeechRecognitionSuccess>());
      final success = outcome as SpeechRecognitionSuccess;
      expect(success.recognizedWords, 'hello world');
      expect(success.confidence, 0.93);
      expect(success.hasConfidenceRating, isTrue);
    });

    test('có chữ + confidence thấp → Success (confidence vẫn giữ)', () {
      final success = mapSpeechResultToOutcome('banana', 0.31, true)
          as SpeechRecognitionSuccess;
      expect(success.recognizedWords, 'banana');
      expect(success.confidence, 0.31);
      expect(success.hasConfidenceRating, isTrue);
    });

    test('không có rating (plugin trả -1) → Success(confidence = null)', () {
      final success = mapSpeechResultToOutcome('apple', -1, false)
          as SpeechRecognitionSuccess;
      expect(success.hasConfidenceRating, isFalse);
      expect(success.confidence, isNull);
      expect(success.recognizedWords, 'apple');
    });

    test('chuỗi rỗng → NoSpeech', () {
      expect(
        mapSpeechResultToOutcome('', 0, false),
        isA<NoSpeechOutcome>(),
      );
    });

    test('toàn khoảng trắng → NoSpeech', () {
      expect(
        mapSpeechResultToOutcome('   ', 0, false),
        isA<NoSpeechOutcome>(),
      );
    });
  });

  group('mapSpeechErrorToOutcome', () {
    test('error_permission → PermissionDenied', () {
      expect(
        mapSpeechErrorToOutcome('error_permission'),
        isA<PermissionDeniedOutcome>(),
      );
    });

    test('error_no_match → NoSpeech', () {
      expect(
        mapSpeechErrorToOutcome('error_no_match'),
        isA<NoSpeechOutcome>(),
      );
    });

    test('error_speech_timeout → NoSpeech', () {
      expect(
        mapSpeechErrorToOutcome('error_speech_timeout'),
        isA<NoSpeechOutcome>(),
      );
    });

    test('error_language_not_supported → LocaleUnavailable', () {
      expect(
        mapSpeechErrorToOutcome('error_language_not_supported'),
        isA<LocaleUnavailableOutcome>(),
      );
    });

    test('error_language_unavailable → LocaleUnavailable', () {
      expect(
        mapSpeechErrorToOutcome('error_language_unavailable'),
        isA<LocaleUnavailableOutcome>(),
      );
    });

    test('error_speech_recognizer_disabled → Unavailable', () {
      expect(
        mapSpeechErrorToOutcome('error_speech_recognizer_disabled'),
        isA<UnavailableOutcome>(),
      );
    });

    test('các mã lỗi khác → Failure kèm mã lỗi trong message', () {
      const codes = [
        'error_audio_error',
        'error_client',
        'error_network',
        'error_network_timeout',
        'error_busy',
        'error_server',
        'error_server_disconnected',
        'error_too_many_requests',
        'error_retry',
        'error_unknown (1234)',
      ];
      for (final code in codes) {
        final outcome = mapSpeechErrorToOutcome(code);
        expect(outcome, isA<FailureOutcome>(), reason: '$code phải là Failure');
        expect((outcome as FailureOutcome).message, code);
      }
    });
  });

  group('containsLocale', () {
    test('en_US khớp en_US', () {
      expect(containsLocale(['en_US'], 'en_US'), isTrue);
    });

    test('en-US khớp en_US (dấu phân cách khác)', () {
      expect(containsLocale(['en-US'], 'en_US'), isTrue);
    });

    test('EN_us khớp en_US (hoa thường)', () {
      expect(containsLocale(['EN_us'], 'en_US'), isTrue);
    });

    test('chỉ có en_GB → false', () {
      expect(containsLocale(['en_GB'], 'en_US'), isFalse);
    });

    test('danh sách rỗng → false', () {
      expect(containsLocale([], 'en_US'), isFalse);
    });
  });
}
