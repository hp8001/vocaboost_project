import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_result.dart';
import 'fake_speech_recognition_service.dart';

void main() {
  group('FakeSpeechRecognitionService', () {
    test('trả về outcome đã đặt và đếm listenOnce', () async {
      final fake = FakeSpeechRecognitionService(
        outcome: const SpeechRecognitionOutcome.permissionDenied(),
      );

      final outcome = await fake.listenOnce();
      expect(outcome, isA<PermissionDeniedOutcome>());
      expect(fake.listenOnceCalls, 1);
    });

    test('mặc định không đặt outcome → NoSpeech', () async {
      final fake = FakeSpeechRecognitionService();
      expect(await fake.listenOnce(), isA<NoSpeechOutcome>());
    });

    test('cancel/dispose đếm đúng số lần gọi', () async {
      final fake = FakeSpeechRecognitionService();
      await fake.cancel();
      await fake.dispose();
      expect(fake.cancelCalls, 1);
      expect(fake.disposeCalls, 1);
    });
  });
}
