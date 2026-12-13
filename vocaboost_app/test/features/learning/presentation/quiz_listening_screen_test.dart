import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/services/language_detection_service.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/widgets/app_button.dart';
import 'package:vocaboost_app/core/widgets/app_card.dart';
import 'package:vocaboost_app/core/widgets/app_progress_bar.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/quiz_listening_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_language_detection_service.dart';
import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Vocabulary vocab({
  required String id,
  required String word,
  required String meaning,
  String ipa = '/ipa/',
}) =>
    Vocabulary(
      id: id,
      word: word,
      meaning: meaning,
      ipa: ipa,
      exampleEn: '',
      exampleVi: '',
      topicId: 'family',
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: true,
    );

WordProgress makeProgress({required String wordId, DateTime? next}) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: next ?? DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 3,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: false,
      lastPronunciationConfidence: 0.9,
    );

List<Vocabulary> fourFamilyWords() => [
      vocab(id: 'w1', word: 'mother', meaning: 'mẹ'),
      vocab(id: 'w2', word: 'father', meaning: 'bố'),
      vocab(id: 'w3', word: 'sister', meaning: 'chị gái'),
      vocab(id: 'w4', word: 'grandmother', meaning: 'bà'),
    ];

Map<String, WordProgress> fourDueProgress() => {
      'w1': makeProgress(
          wordId: 'w1', next: DateTime.utc(2026, 11, 18, 8, 0)),
      'w2': makeProgress(
          wordId: 'w2', next: DateTime.utc(2026, 11, 19, 8, 0)),
      'w3': makeProgress(
          wordId: 'w3', next: DateTime.utc(2026, 11, 20, 0, 0)),
      'w4': makeProgress(
          wordId: 'w4', next: DateTime.utc(2026, 11, 20, 6, 0)),
    };

final t0 = DateTime.utc(2026, 11, 20, 8, 0);

Future<void> pumpListen(
  WidgetTester tester, {
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  FakeStudySessionSink? sink,
  FakeLanguageDetectionService? detection,
  FakeTtsService? tts,
  GoRouter? router,
}) async {
  final r = router ??
      GoRouter(
        initialLocation: '/quiz/listen',
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('HOME'))),
          ),
          GoRoute(
            path: '/topics',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('TOPICS'))),
          ),
          GoRoute(
            path: '/quiz/listen',
            builder: (_, _) => const QuizListeningScreen(),
          ),
        ],
      );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        vocabularyRepositoryProvider.overrideWithValue(
          vocab ?? FakeVocabularyRepository(vocabularies: fourFamilyWords()),
        ),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(
            topics: topicsForVocabs(vocab?.vocabularies ?? fourFamilyWords()),
          ),
        ),
        progressRepositoryProvider.overrideWithValue(
          progress ?? FakeProgressRepository(progressByWord: fourDueProgress()),
        ),
        studySessionSinkProvider.overrideWithValue(
          sink ?? FakeStudySessionSink(),
        ),
        nowProvider.overrideWithValue(() => t0),
        quizRandomProvider.overrideWithValue(math.Random(42)),
        languageDetectionServiceProvider.overrideWithValue(
          detection ??
              FakeLanguageDetectionService(
                onDetect: (text) =>
                    const HeuristicLanguageDetectionService()
                        .detectLanguageCode(text),
              ),
        ),
        ttsServiceProvider.overrideWithValue(tts ?? FakeTtsService()),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  group('trạng thái input (L16 input)', () {
    testWidgets('hiện đủ thành phần; từ đích không bị lộ', (tester) async {
      await pumpListen(tester);
      await settle(tester);

      expect(find.text('Nghe và gõ'), findsOneWidget);
      expect(find.text('1/4'), findsOneWidget);
      final renderN = tester.renderObject<RenderParagraph>(find.text('1/4'));
      final painterN = TextPainter(
        text: TextSpan(text: 'Ag', style: renderN.text.style),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(renderN.size.height, closeTo(painterN.height, 0.5));
      expect(find.byType(AppProgressBar), findsOneWidget);
      expect(find.text('Chạm để nghe từ'), findsOneWidget);
      expect(find.byKey(const ValueKey('listen-speaker')), findsOneWidget);
      expect(find.text('Nghe chậm'), findsOneWidget);
      expect(find.text('Từ bạn nghe được'), findsOneWidget);

      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Kiểm tra'),
      );
      expect(button.onPressed, isNull);

      // Từ đích KHÔNG xuất hiện trong UI trước khi trả lời.
      expect(find.text('mother'), findsNothing);
      // Semantics trung tính, không chứa từ đích.
      expect(find.bySemanticsLabel('Nghe từ'), findsOneWidget);
      expect(find.bySemanticsLabel('mother'), findsNothing);
    });
  });

  group('phát âm', () {
    testWidgets('loa lớn → speak(word) với slow=false', (tester) async {
      final tts = FakeTtsService();
      await pumpListen(tester, tts: tts);
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey('listen-speaker')));
      await tester.pump();
      expect(tts.spoken, ['mother']);
      expect(tts.spokenSlow, [false]);
    });

    testWidgets('Nghe chậm → speak(word) với slow=true', (tester) async {
      final tts = FakeTtsService();
      await pumpListen(tester, tts: tts);
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey('listen-speak-slow')));
      await tester.pump();
      expect(tts.spoken, ['mother']);
      expect(tts.spokenSlow, [true]);
    });

    testWidgets('chạm lại đúng nút đang phát → dừng (không phát mới)',
        (tester) async {
      final tts = FakeTtsService();
      await pumpListen(tester, tts: tts);
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey('listen-speak-slow')));
      await tester.pump();
      final stopAfterFirst = tts.stopCalls;
      await tester.tap(find.byKey(const ValueKey('listen-speak-slow')));
      await tester.pump();
      expect(tts.stopCalls, greaterThan(stopAfterFirst));
      expect(tts.spoken.length, 1);
    });

    testWidgets('chạm nút khác khi đang phát → dừng cũ rồi phát mới',
        (tester) async {
      final tts = FakeTtsService();
      await pumpListen(tester, tts: tts);
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey('listen-speaker')));
      await tester.pump();
      final stopBefore = tts.stopCalls;

      await tester.tap(find.byKey(const ValueKey('listen-speak-slow')));
      await tester.pump();
      expect(tts.stopCalls, greaterThan(stopBefore));
      expect(tts.spoken.length, 2);
      expect(tts.spoken.last, 'mother');
      expect(tts.spokenSlow.last, isTrue);
    });
  });

  group('lỗi âm thanh', () {
    testWidgets('onError thật → hiện SnackBar tiếng Việt', (tester) async {
      final tts = FakeTtsService();
      await pumpListen(tester, tts: tts);
      await settle(tester);

      tts.onErrorCallback!('engine error');
      await tester.pump();
      expect(find.textContaining('Không phát được âm thanh'), findsOneWidget);
    });

    testWidgets('stop do màn yêu cầu: onError sau stop KHÔNG hiện SnackBar; lỗi thật vẫn hiện', (tester) async {
      final tts = FakeTtsService();
      tts.onStop = () async => tts.onErrorCallback!('stop-err');
      await pumpListen(tester, tts: tts);
      await settle(tester);

      // Bắt đầu phát thường.
      await tester.tap(find.byKey(const ValueKey('listen-speaker')));
      await tester.pump();

      // Chạm 'Nghe chậm' → stop (bắn onError trong cửa sổ _stopRequested) rồi phát mới.
      await tester.tap(find.byKey(const ValueKey('listen-speak-slow')));
      await tester.pump();
      expect(find.textContaining('Không phát được âm thanh'), findsNothing);

      // Lỗi thật (không theo sau stop) vẫn hiện SnackBar.
      tts.onErrorCallback!('real error');
      await tester.pump();
      expect(find.textContaining('Không phát được âm thanh'), findsOneWidget);
    });
  });

  group('đúng (L16 correct)', () {
    testWidgets('nhập đúng → Chính xác! + thẻ lộ đáp án; loa vẫn phát lại được', (tester) async {
      final tts = FakeTtsService();
      await pumpListen(tester, tts: tts);
      await settle(tester);

      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      await tester.tap(find.text('Kiểm tra'));
      await tester.pumpAndSettle();

      expect(find.text('Chính xác!'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppCard), matching: find.text('mother')),
        findsOneWidget,
      );
      expect(find.text('/ipa/ · mẹ'), findsOneWidget);
      expect(find.text('Tiếp tục'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);

      // Phát lại được kể cả sau khi đã trả lời.
      await tester.tap(find.byKey(const ValueKey('listen-speaker')));
      await tester.pump();
      expect(tts.spoken.length, greaterThanOrEqualTo(1));
    });
  });

  group('sai (L16 wrong)', () {
    testWidgets('nhập sai → feedback đáp án đúng + thẻ lộ đáp án', (tester) async {
      await pumpListen(tester);
      await settle(tester);

      await tester.enterText(find.byType(TextField), 'mothe');
      await tester.pump();
      await tester.tap(find.text('Kiểm tra'));
      await tester.pumpAndSettle();

      expect(find.text('Chưa đúng. Đáp án đúng: mother'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppCard), matching: find.text('mother')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);
    });
  });

  group('thẻ lộ đáp án khi ipa rỗng', () {
    testWidgets('chỉ hiện nghĩa, không có dấu ·', (tester) async {
      final vocabs = [
        vocab(id: 'w1', word: 'mother', meaning: 'mẹ', ipa: ''),
        vocab(id: 'w2', word: 'father', meaning: 'bố'),
        vocab(id: 'w3', word: 'sister', meaning: 'chị gái'),
        vocab(id: 'w4', word: 'grandmother', meaning: 'bà'),
      ];
      await pumpListen(
        tester,
        vocab: FakeVocabularyRepository(vocabularies: vocabs),
      );
      await settle(tester);

      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      await tester.tap(find.text('Kiểm tra'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: find.byType(AppCard), matching: find.text('mother')),
        findsOneWidget,
      );
      expect(find.text('mẹ'), findsOneWidget);
      expect(find.textContaining('·'), findsNothing);
    });
  });

  group('sang câu mới', () {
    testWidgets('dừng phát + ô reset + nút Kiểm tra vô hiệu', (tester) async {
      final tts = FakeTtsService();
      await pumpListen(tester, tts: tts);
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey('listen-speaker')));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      await tester.tap(find.text('Kiểm tra'));
      await tester.pumpAndSettle();
      final stopBeforeNext = tts.stopCalls;

      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      await tester.pump();

      expect(find.text('2/4'), findsOneWidget);
      expect(find.text('father'), findsNothing);
      expect(find.text('mother'), findsNothing);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, isEmpty);
      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Kiểm tra'),
      );
      expect(button.onPressed, isNull);
      expect(tts.stopCalls, greaterThan(stopBeforeNext));
    });
  });

  group('trống & lỗi & hoàn thành', () {
    testWidgets('hoàn thành → recap + Về Trang chủ → /home', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await pumpListen(tester);
      await settle(tester);

      const words = ['mother', 'father', 'sister', 'grandmother'];
      for (var i = 0; i < words.length; i++) {
        await tester.enterText(find.byType(TextField), words[i]);
        await tester.pump();
        await tester.tap(find.text('Kiểm tra'));
        await tester.pumpAndSettle();
        if (i < words.length - 1) {
          await tester.tap(find.text('Tiếp tục'));
          await tester.pumpAndSettle();
        }
      }

      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();

      expect(find.text('Hoàn thành phiên học'), findsOneWidget);
      expect(find.text('Về Trang chủ'), findsOneWidget);

      await tester.tap(find.text('Về Trang chủ'));
      await tester.pumpAndSettle();
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('empty: Hãy học thêm từ + Học từ mới → /topics',
        (tester) async {
      await pumpListen(tester, progress: FakeProgressRepository());
      await settle(tester);
      expect(find.text('Hãy học thêm từ'), findsOneWidget);

      await tester.tap(find.text('Học từ mới'));
      await settle(tester);
      expect(find.text('TOPICS'), findsOneWidget);
    });

    testWidgets('offline-exception → lỗi + Thử lại', (tester) async {
      final vocabRepo =
          FakeVocabularyRepository(vocabularies: fourFamilyWords());
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();
      await pumpListen(
        tester,
        vocab: vocabRepo,
        progress: FakeProgressRepository(progressByWord: fourDueProgress()),
      );
      await settle(tester);
      expect(find.textContaining('Chưa có dữ liệu offline'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });
  });

  group('không overflow ở 360×640 textScale 1.3 + bàn phím', () {
    testWidgets('input / correct / wrong / empty / error với viewInsets 300',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetViewInsets);

      await pumpListen(tester);
      await settle(tester);
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      await tester.ensureVisible(find.text('Kiểm tra'));
      await tester.tap(find.text('Kiểm tra'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await pumpListen(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'mothe');
      await tester.pump();
      await tester.ensureVisible(find.text('Kiểm tra'));
      await tester.tap(find.text('Kiểm tra'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await pumpListen(tester, progress: FakeProgressRepository());
      await settle(tester);
      expect(tester.takeException(), isNull);

      final vocabRepo =
          FakeVocabularyRepository(vocabularies: fourFamilyWords());
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();
      await pumpListen(
        tester,
        vocab: vocabRepo,
        progress: FakeProgressRepository(progressByWord: fourDueProgress()),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
