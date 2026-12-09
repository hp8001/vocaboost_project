import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/core/widgets/app_chip.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/vocab_list_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress _progress({
  required String wordId,
  required String state,
  required double stability,
  int totalReviews = 3,
  DateTime? nextReviewDate,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: stability,
      difficulty: 5.0,
      nextReviewDate: nextReviewDate ?? DateTime.utc(2026, 11, 30),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: totalReviews,
      correctReviews: totalReviews,
      state: state,
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

Future<GoRouter> pumpList(
  WidgetTester tester, {
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  GoRouter? router,
}) async {
  final r = router ??
      GoRouter(
        initialLocation: '/topics/family',
        routes: [
          GoRoute(
            path: '/topics',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('TOPICS_ROOT'))),
          ),
          GoRoute(
            path: '/topics/:topicId',
            builder: (_, _) => const VocabListScreen(topicId: 'family'),
          ),
        ],
      );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(
            topics: [makeTopic(nameVi: 'Gia đình', totalWords: 4)],
          ),
        ),
        vocabularyRepositoryProvider.overrideWithValue(
          vocab ??
              FakeVocabularyRepository(
                vocabularies: [
                  makeVocabulary(id: 'w1', word: 'mother'),
                  makeVocabulary(id: 'w2', word: 'father'),
                  makeVocabulary(id: 'w3', word: 'brother'),
                  makeVocabulary(id: 'w4', word: 'sister'),
                ],
              ),
        ),
        progressRepositoryProvider.overrideWithValue(
          progress ?? FakeProgressRepository(),
        ),
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 20, 8, 0)),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  await tester.pumpAndSettle();
  return r;
}

void main() {
  // flutter_test dùng font Ahem (mỗi ký tự là ô vuông = cỡ chữ) → chuỗi rộng
  // hơn nhiều so với font thật, làm Wrap đẩy xuống dòng dù ở 1.0x. Nạp font hệ
  // thống thật (Segoe UI) dưới tên 'Roboto' để đo layout sát với thiết bị.
  var realFontLoaded = false;

  setUpAll(() async {
    final fontFile = File(r'C:\Windows\Fonts\segoeui.ttf');
    if (!fontFile.existsSync()) return;
    final bytes = fontFile.readAsBytesSync();
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    realFontLoaded = true;
  });

  group('VocabListScreen — nối tiến độ (L13)', () {
    testWidgets('chip trạng thái từng từ theo word_progress', (tester) async {
      await pumpList(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {
            'w2': _progress(wordId: 'w2', state: 'learning', stability: 0.5),
            'w3': _progress(wordId: 'w3', state: 'review', stability: 3),
            'w4': _progress(
              wordId: 'w4',
              state: 'review',
              stability: 16,
              totalReviews: 3,
            ),
          },
        ),
      );

      // Hàng chip lọc giờ là: Tất cả / Mới / Đến hạn / Ôn lại / Thuần thục.
      // 'Đang học' chỉ còn ở chip từng dòng của w2 (state learning) — chip lọc
      // 'Đang học' đã được thay bằng 'Đến hạn' (P10-2b).
      expect(find.text('Mới'), findsNWidgets(2));
      expect(find.text('Đang học'), findsOneWidget);
      expect(find.text('Đến hạn'), findsOneWidget);
      expect(find.text('Ôn lại'), findsNWidgets(2));
      expect(find.text('Thuần thục'), findsNWidgets(2));
    });

    testWidgets('thẻ tóm tắt: "Đã thuần thục x/N từ — y% hoàn thành"', (tester) async {
      await pumpList(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {
            'w1': _progress(
              wordId: 'w1',
              state: 'review',
              stability: 16,
              totalReviews: 3,
            ),
          },
        ),
      );

      expect(find.text('Đã thuần thục 1/4 từ'), findsOneWidget);
      expect(find.text('25% hoàn thành'), findsOneWidget);
    });

    testWidgets('chip lọc lọc đúng danh sách', (tester) async {
      await pumpList(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {
            'w1': _progress(
              wordId: 'w1',
              state: 'review',
              stability: 16,
              totalReviews: 3,
            ),
            // w2 có tiến độ và đã đến hạn (nextReviewDate quá khứ so với now).
            'w2': _progress(
              wordId: 'w2',
              state: 'learning',
              stability: 0.5,
              nextReviewDate: DateTime.utc(2026, 11, 10),
            ),
            'w3': _progress(wordId: 'w3', state: 'review', stability: 3),
          },
        ),
      );

      expect(find.text('mother'), findsOneWidget);
      expect(find.text('father'), findsOneWidget);
      expect(find.text('brother'), findsOneWidget);
      expect(find.text('sister'), findsOneWidget);

      await tester.tap(find.widgetWithText(AppChip, 'Mới'));
      await tester.pumpAndSettle();
      expect(find.text('mother'), findsNothing);
      expect(find.text('father'), findsNothing);
      expect(find.text('brother'), findsNothing);
      expect(find.text('sister'), findsOneWidget);

      // 'Đến hạn' phủ đủ 3 loại:
      // - có progress và đến hạn (w2) → hiện
      // - có progress nhưng chưa đến hạn (w1, w3) → không hiện
      // - từ mới, chưa có progress (w4) → không hiện
      await tester.tap(find.widgetWithText(AppChip, 'Đến hạn'));
      await tester.pumpAndSettle();
      expect(find.text('father'), findsOneWidget);
      expect(find.text('mother'), findsNothing);
      expect(find.text('brother'), findsNothing);
      expect(find.text('sister'), findsNothing);

      // Chip lọc 'Đang học' không còn tồn tại.
      expect(find.widgetWithText(AppChip, 'Đang học'), findsNothing);

      await tester.tap(find.widgetWithText(AppChip, 'Ôn lại'));
      await tester.pumpAndSettle();
      expect(find.text('brother'), findsOneWidget);

      await tester.tap(find.widgetWithText(AppChip, 'Thuần thục'));
      await tester.pumpAndSettle();
      expect(find.text('mother'), findsOneWidget);
    });

    testWidgets('lỗi đọc tiến độ: không crash, từ hiện Mới, ẩn thẻ tóm tắt', (tester) async {
      await pumpList(
        tester,
        progress: FakeProgressRepository(errorToThrow: Exception('boom')),
      );

      expect(find.text('mother'), findsOneWidget);
      expect(find.text('Chưa thể tải tiến độ học.'), findsOneWidget);
      expect(find.textContaining('Đã thuần thục'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Back khi mở thẳng /topics/family → go /topics', (tester) async {
      final router = GoRouter(
        initialLocation: '/topics/family',
        routes: [
          GoRoute(
            path: '/topics',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('TOPICS_ROOT'))),
          ),
          GoRoute(
            path: '/topics/:topicId',
            builder: (_, _) => const VocabListScreen(topicId: 'family'),
          ),
        ],
      );
      await pumpList(tester, router: router);
      expect(router.state.matchedLocation, '/topics/family');

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/topics');
    });
  });

  group('VocabListScreen — thẻ tiến độ không tràn (P-FIX P7b-3)', () {
    Future<void> pumpOverflow(
      WidgetTester tester, {
      required int total,
      required Map<String, WordProgress> progress,
    }) async {
      final r = GoRouter(
        initialLocation: '/topics/family',
        routes: [
          GoRoute(
            path: '/topics',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('TOPICS_ROOT'))),
          ),
          GoRoute(
            path: '/topics/:topicId',
            builder: (_, _) => const VocabListScreen(topicId: 'family'),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => Stream.value('u1')),
            topicRepositoryProvider.overrideWithValue(
              FakeTopicRepository(
                topics: [makeTopic(nameVi: 'Gia đình', totalWords: total)],
              ),
            ),
            vocabularyRepositoryProvider.overrideWithValue(
              FakeVocabularyRepository(
                vocabularies: [
                  for (var i = 1; i <= total; i++)
                    makeVocabulary(id: 'w$i', word: 'word$i'),
                ],
              ),
            ),
            progressRepositoryProvider.overrideWithValue(
              FakeProgressRepository(progressByWord: progress),
            ),
            nowProvider.overrideWithValue(
              () => DateTime.utc(2026, 11, 20, 8, 0),
            ),
          ],
          child: MaterialApp.router(routerConfig: r),
        ),
      );
      await tester.pumpAndSettle();
    }

    Map<String, WordProgress> masteredUpTo(int n) => {
          for (var i = 1; i <= n; i++)
            'w$i': _progress(wordId: 'w$i', state: 'review', stability: 16),
        };

    void setViewport(WidgetTester tester, double scale) {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }

    testWidgets('không overflow ở 360×640 với 0.85/1.0/1.15/1.3x (1/10, 10/10, 0/10)',
        (tester) async {
      for (final scale in [0.85, 1.0, 1.15, 1.3]) {
        setViewport(tester, scale);

        await pumpOverflow(tester, total: 10, progress: masteredUpTo(1));
        expect(tester.takeException(), isNull, reason: '1/10 @ $scale');

        await pumpOverflow(tester, total: 10, progress: masteredUpTo(10));
        expect(tester.takeException(), isNull, reason: '10/10 @ $scale');

        await pumpOverflow(tester, total: 10, progress: {});
        expect(tester.takeException(), isNull, reason: '0/10 @ $scale');
      }
    });

    testWidgets('ở 1.0x: hai chữ cùng một hàng và cách nhau ≥12dp', (tester) async {
      expect(realFontLoaded, isTrue,
          reason: 'Không nạp được font hệ thống để đo layout thật ở 360dp');
      setViewport(tester, 1.0);
      await pumpOverflow(tester, total: 10, progress: masteredUpTo(1));

      final left = tester.getRect(find.text('Đã thuần thục 1/10 từ'));
      final right = tester.getRect(find.text('10% hoàn thành'));

      // Cùng một hàng: khoảng tung của hai chữ phải chồng lên nhau.
      expect(left.bottom > right.top && right.bottom > left.top, isTrue,
          reason: 'hai chữ phải nằm trên cùng một hàng ở 1.0x');
      expect(right.left - left.right >= 12.0, isTrue,
          reason: 'khoảng cách tối thiểu giữa hai chữ là 12dp');
    });

    testWidgets('hàng chip lọc cuộn ngang được, không bị cắt cứng (1.3x)',
        (tester) async {
      setViewport(tester, 1.3);
      await pumpOverflow(tester, total: 10, progress: {});

      final scrollable = tester.widget<SingleChildScrollView>(
        find.ancestor(
          of: find.widgetWithText(AppChip, 'Tất cả'),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(scrollable.scrollDirection, Axis.horizontal);

      await tester.drag(find.byType(SingleChildScrollView).first, const Offset(-300, 0));
      await tester.pump();
      expect(find.widgetWithText(AppChip, 'Thuần thục'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
