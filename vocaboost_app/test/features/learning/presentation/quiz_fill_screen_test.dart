import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/services/language_detection_service.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/widgets/app_button.dart';
import 'package:vocaboost_app/core/widgets/app_progress_bar.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/quiz_fill_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_language_detection_service.dart';
import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Vocabulary vocab({
  required String id,
  required String word,
  required String meaning,
  String exampleEn = '',
}) =>
    Vocabulary(
      id: id,
      word: word,
      meaning: meaning,
      ipa: '/ipa/',
      exampleEn: exampleEn,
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
      vocab(
        id: 'w1',
        word: 'mother',
        meaning: 'mẹ',
        exampleEn: 'My mother cooks dinner every evening.',
      ),
      vocab(
        id: 'w2',
        word: 'father',
        meaning: 'bố',
        exampleEn: 'My father works hard.',
      ),
      vocab(
        id: 'w3',
        word: 'sister',
        meaning: 'chị gái',
        exampleEn: 'My sister is tall.',
      ),
      vocab(
        id: 'w4',
        word: 'grandmother',
        meaning: 'bà',
        exampleEn: 'My grandmother tells stories.',
      ),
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

Future<void> pumpFill(
  WidgetTester tester, {
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  FakeStudySessionSink? sink,
  FakeLanguageDetectionService? detection,
  GoRouter? router,
}) async {
  final r = router ??
      GoRouter(
        initialLocation: '/quiz/fill',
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
            path: '/quiz/fill',
            builder: (_, _) => const QuizFillScreen(),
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
                onDetect: (text) => const HeuristicLanguageDetectionService()
                    .detectLanguageCode(text),
              ),
        ),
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
  group('trạng thái input (L15 input)', () {
    testWidgets('hiện thẻ nghĩa, gợi ý, câu, ô nhập, nút Kiểm tra vô hiệu', (tester) async {
      await pumpFill(tester);
      await settle(tester);

      expect(find.text('Điền từ'), findsOneWidget);
      expect(find.text('1/4'), findsOneWidget);
      // P-FIX P7b-2b: trailing '1/4' phải một dòng.
      final renderN = tester.renderObject<RenderParagraph>(find.text('1/4'));
      final painterN = TextPainter(
        text: TextSpan(text: 'Ag', style: renderN.text.style),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(renderN.size.height, closeTo(painterN.height, 0.5));
      expect(find.byType(AppProgressBar), findsOneWidget);
      expect(find.text('Nhập từ tiếng Anh có nghĩa'), findsOneWidget);
      expect(find.text('mẹ'), findsOneWidget);
      expect(find.text('Gợi ý: m _ _ _ _ _ (6 chữ cái)'), findsOneWidget);
      expect(find.text('My ______ cooks dinner every evening.'), findsOneWidget);
      expect(find.text('Từ tiếng Anh'), findsOneWidget);

      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Kiểm tra'),
      );
      expect(button.onPressed, isNull);
    });
  });

  group('nút vô hiệu khi rỗng', () {
    testWidgets('nhập khoảng trắng → nút vẫn vô hiệu', (tester) async {
      await pumpFill(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Kiểm tra'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('nhập chữ → nút bật', (tester) async {
      await pumpFill(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Kiểm tra'),
      );
      expect(button.onPressed, isNotNull);
    });
  });

  group('sai ngôn ngữ (L15 wrong_language)', () {
    testWidgets('nhập tiếng Việt → lỗi ngôn ngữ, không khóa ô, nhập lại được', (tester) async {
      await pumpFill(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'mẹ');
      await tester.pump();
      await tester.tap(find.text('Kiểm tra'));
      await tester.pumpAndSettle();

      expect(find.text('Vui lòng nhập từ bằng tiếng Anh.'), findsOneWidget);
      expect(find.text('1/4'), findsOneWidget);
      expect(find.text('Tiếp tục'), findsNothing);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isFalse);

      // Sửa chữ → xóa lỗi, vẫn ở đúng câu.
      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      expect(find.text('Vui lòng nhập từ bằng tiếng Anh.'), findsNothing);
    });
  });

  group('đúng (L15 correct)', () {
    testWidgets('nhập đúng → khóa ô + xanh + Chính xác! + Tiếp tục; câu mới reset', (tester) async {
      await pumpFill(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      await tester.tap(find.text('Kiểm tra'));
      await tester.pumpAndSettle();

      expect(find.text('Chính xác!'), findsOneWidget);
      expect(find.text('Tiếp tục'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);
      expect(field.controller!.text, 'mother');

      // Tiếp tục → câu 2: ô rỗng, nút Kiểm tra vô hiệu.
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.text('2/4'), findsOneWidget);
      final field2 = tester.widget<TextField>(find.byType(TextField));
      expect(field2.controller!.text, isEmpty);
      final button = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Kiểm tra'),
      );
      expect(button.onPressed, isNull);
    });
  });

  group('sai (L15 wrong)', () {
    testWidgets('nhập sai → khóa ô + đỏ + feedback đáp án đúng', (tester) async {
      await pumpFill(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'mothe');
      await tester.pump();
      await tester.tap(find.text('Kiểm tra'));
      await tester.pumpAndSettle();

      expect(find.text('Chưa đúng. Đáp án đúng: mother'), findsOneWidget);
      expect(find.text('Tiếp tục'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);
      expect(field.controller!.text, 'mothe');
    });
  });

  group('trống & lỗi & hoàn thành', () {
    testWidgets('empty: Hãy học thêm từ + Học từ mới → /topics', (tester) async {
      await pumpFill(tester, progress: FakeProgressRepository());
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
      await pumpFill(
        tester,
        vocab: vocabRepo,
        progress: FakeProgressRepository(progressByWord: fourDueProgress()),
      );
      await settle(tester);
      expect(find.textContaining('Chưa có dữ liệu offline'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
    });

    testWidgets('hoàn thành → recap + Về Trang chủ → /home', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await pumpFill(tester);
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

      // Câu cuối: bấm Tiếp tục để hoàn thành phiên.
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();

      expect(find.text('Hoàn thành phiên học'), findsOneWidget);
      expect(find.text('Về Trang chủ'), findsOneWidget);

      await tester.tap(find.text('Về Trang chủ'));
      await tester.pumpAndSettle();
      expect(find.text('HOME'), findsOneWidget);
    });
  });

  group('dòng câu ẩn khi exampleEn không chứa từ', () {
    testWidgets('exampleEn null-match → không hiện dòng câu', (tester) async {
      final vocabs = [
        vocab(
          id: 'w1',
          word: 'parent',
          meaning: 'cha mẹ',
          exampleEn: 'My parents are kind.',
        ),
        vocab(
          id: 'w2',
          word: 'father',
          meaning: 'bố',
          exampleEn: 'My father works.',
        ),
        vocab(
          id: 'w3',
          word: 'sister',
          meaning: 'chị gái',
          exampleEn: 'My sister is tall.',
        ),
        vocab(
          id: 'w4',
          word: 'grandmother',
          meaning: 'bà',
          exampleEn: 'My grandmother tells stories.',
        ),
      ];
      await pumpFill(
        tester,
        vocab: FakeVocabularyRepository(vocabularies: vocabs),
      );
      await settle(tester);
      expect(find.textContaining('______'), findsNothing);
      expect(find.text('cha mẹ'), findsOneWidget);
    });
  });

  group('không overflow ở 360×640 textScale 1.3 + bàn phím', () {
    testWidgets('input / correct / wrong / empty / error với viewInsets 300', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetViewInsets);

      await pumpFill(tester);
      await settle(tester);
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      await tester.ensureVisible(find.text('Kiểm tra'));
      await tester.tap(find.text('Kiểm tra'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await pumpFill(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'mothe');
      await tester.pump();
      await tester.ensureVisible(find.text('Kiểm tra'));
      await tester.tap(find.text('Kiểm tra'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await pumpFill(tester, progress: FakeProgressRepository());
      await settle(tester);
      expect(tester.takeException(), isNull);

      final vocabRepo =
          FakeVocabularyRepository(vocabularies: fourFamilyWords());
      vocabRepo.errorToThrow = const OfflineDataUnavailableException();
      await pumpFill(
        tester,
        vocab: vocabRepo,
        progress: FakeProgressRepository(progressByWord: fourDueProgress()),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
