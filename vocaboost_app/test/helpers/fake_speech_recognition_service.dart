import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_result.dart';
import 'package:vocaboost_app/features/pronunciation/domain/speech_recognition_service.dart';

/// Fake [SpeechRecognitionService] cho P9-3 (test controller/màn hình).
///
/// Cho phép đặt [outcome] để trả về (mặc định NoSpeech); đếm số lần gọi
/// [listenOnce]/[cancel]/[dispose].
class FakeSpeechRecognitionService implements SpeechRecognitionService {
  FakeSpeechRecognitionService({this.outcome});

  SpeechRecognitionOutcome? outcome;

  int listenOnceCalls = 0;
  int cancelCalls = 0;
  int disposeCalls = 0;

  @override
  Future<SpeechRecognitionOutcome> listenOnce() async {
    listenOnceCalls++;
    return outcome ?? const SpeechRecognitionOutcome.noSpeech();
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}
