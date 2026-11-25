import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/services/flutter_tts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('flutter_tts');

  late List<String> methods;
  late List<dynamic> args;

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    methods = [];
    args = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      args.add(call.arguments);
      return 1;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  List<double> speechRateCalls() {
    final calls = <double>[];
    for (var i = 0; i < methods.length; i++) {
      if (methods[i] == 'setSpeechRate') calls.add(args[i] as double);
    }
    return calls;
  }

  group('FlutterTtsService.speak — đặt lại tốc độ', () {
    test('phát thường lần đầu: KHÔNG gọi setSpeechRate', () async {
      final tts = FlutterTtsService();
      await tts.initialize();
      await tts.speak('father');
      expect(speechRateCalls(), isEmpty);
      expect(methods.contains('speak'), isTrue);
    });

    test('phát chậm: setSpeechRate(0.35) trước speak', () async {
      final tts = FlutterTtsService();
      await tts.initialize();
      await tts.speak('father', slow: true);
      expect(speechRateCalls(), [0.35]);
    });

    test('thường sau chậm: setSpeechRate(0.5) đúng một lần rồi không gọi lại',
        () async {
      final tts = FlutterTtsService();
      await tts.initialize();
      await tts.speak('father', slow: true);
      await tts.speak('father');
      await tts.speak('mother');
      expect(speechRateCalls(), [0.35, 0.5]);
    });

    test('chậm rồi chậm: mỗi lần đều set lại 0.35', () async {
      final tts = FlutterTtsService();
      await tts.initialize();
      await tts.speak('father', slow: true);
      await tts.speak('father', slow: true);
      expect(speechRateCalls(), [0.35, 0.35]);
    });

    test('thường rồi thường: không gọi setSpeechRate lần nào', () async {
      final tts = FlutterTtsService();
      await tts.initialize();
      await tts.speak('father');
      await tts.speak('mother');
      expect(speechRateCalls(), isEmpty);
    });
  });
}
