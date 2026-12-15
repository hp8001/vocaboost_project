import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/flashcard_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/vocab_detail_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress _storedProgress(String wordId) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 5.0,
      difficulty: 4.0,
      nextReviewDate: DateTime.utc(2026, 12, 1),
      lastReviewDate: DateTime.utc(2026, 11, 1),
      totalReviews: 2,
      correctReviews: 2,
      state: 'review',
      lastRating: 4,
      pronunciationBestScore: 90.0,
      isWeak: false,
      lastPronunciationConfidence: null,
    );

/// Chặn fetchByTopic cho tới khi gate hoàn tất — mô phỏng trạng thái đang tải.
class _GatedProgressRepository extends FakeProgressRepository {
  final gate = Completer<void>();

  @override
  Future<Map<String, WordProgress>> fetchByTopic({
    required String uid,
    required String topicId,
  }) async {
    await gate.future;
    return progressByWord;
  }
}

/// Mô phỏng Firestore: sau khi save() xong, lần đọc sau phản ánh từ vừa học
/// (mô phỏng thứ tự thật: save chạy nền unawaited rồi invalidate
/// progressByTopicProvider → refetch thấy bản ghi mới).
class _PersistingProgressRepository extends FakeProgressRepository {
  @override
  Future<void> save({required String uid, required WordProgress progress}) async {
    progressByWord = {...progressByWord, progress.wordId: progress};
    await super.save(uid: uid, progress: progress);
  }
}

Future<GoRouter> pumpDetail(
  WidgetTester tester, {
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  FakeStudySessionSink? sink,
  bool settle = true,
}) async {
  final r = GoRouter(
    initialLocation: '/topics/family/vocab/w2',
    routes: [
      GoRoute(
        path: '/topics',
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('TOPICS_ROOT'))),
      ),
      GoRoute(
        path: '/topics/:topicId',
        builder: (_, _) => const Scaffold(
          body: Center(child: Text('TOPICS_FAMILY')),
        ),
      ),
      GoRoute(
        path: '/topics/:topicId/vocab/:wordId',
        builder: (context, state) => VocabDetailScreen(
          topicId: state.pathParameters['topicId']!,
          wordId: state.pathParameters['wordId']!,
          vocabulary: state.extra as Vocabulary?,
        ),
      ),
      GoRoute(
        path: '/pronunciation/word/:wordId',
        builder: (_, _) => const Scaffold(
          body: Center(child: Text('PRONUNCIATION_WORD')),
        ),
      ),
      GoRoute(
        path: '/learn/:topicId/word/:wordId',
        builder: (context, state) => FlashcardScreen(
          topicId: state.pathParameters['topicId']!,
          wordId: state.pathParameters['wordId']!,
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(topics: [makeTopic(nameVi: 'Gia đình')]),
        ),
        vocabularyRepositoryProvider.overrideWithValue(
          vocab ??
              FakeVocabularyRepository(
                vocabularies: [makeVocabulary(id: 'w2', word: 'father')],
              ),
        ),
        progressRepositoryProvider.overrideWithValue(
          progress ?? FakeProgressRepository(),
        ),
        studySessionSinkProvider.overrideWithValue(
          sink ?? FakeStudySessionSink(),
        ),
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 20, 8, 0)),
        ttsServiceProvider.overrideWithValue(FakeTtsService()),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return r;
}

void main() {
  group('VocabDetailScreen — nút "Học từ này" (P10-2b)', () {
    testWidgets('hiện nút cho từ mới (chưa có progress)', (tester) async {
      await pumpDetail(tester);

      expect(find.text('Học từ này'), findsOneWidget);
    });

    testWidgets('không hiện khi từ đã học (đã có progress)', (tester) async {
      await pumpDetail(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {'w2': _storedProgress('w2')},
        ),
      );

      expect(find.text('Học từ này'), findsNothing);
    });

    testWidgets('đang tải progress → nút ẩn; sau khi tải xong → hiện', (tester) async {
      final gated = _GatedProgressRepository();
      await pumpDetail(tester, progress: gated, settle: false);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Học từ này'), findsNothing);

      gated.gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Học từ này'), findsOneWidget);
    });

    testWidgets('lỗi đọc progress → nút ẩn, màn không crash', (tester) async {
      await pumpDetail(
        tester,
        progress: FakeProgressRepository(errorToThrow: Exception('boom')),
      );

      expect(find.text('Học từ này'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('bấm nút → điều hướng đúng route /learn/family/word/w2', (tester) async {
      final r = await pumpDetail(tester);

      await tester.tap(find.text('Học từ này'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(r.state.matchedLocation, '/learn/family/word/w2');
    });

    testWidgets(
        'học xong quay lại → nút biến mất (save nền rồi invalidate progressByTopicProvider)',
        (tester) async {
      final persisting = _PersistingProgressRepository();
      final sink = FakeStudySessionSink();
      final r = await pumpDetail(tester, progress: persisting, sink: sink);
      expect(find.text('Học từ này'), findsOneWidget);

      // Vào màn học riêng từ này.
      await tester.tap(find.text('Học từ này'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Học xong từ duy nhất.
      await tester.tap(find.text('father'));
      await tester.pump();
      await tester.tap(find.text('Dễ'));
      await tester.pump();

      expect(find.text('Hoàn thành phiên học'), findsOneWidget);
      expect(sink.accepted, hasLength(1));

      // Xong → quay lại màn chi tiết: progress được invalidate → refetch thấy
      // từ đã học → nút biến mất, không cần reload tay.
      await tester.tap(find.text('Xong'));
      await tester.pumpAndSettle();

      expect(r.state.matchedLocation, '/topics/family/vocab/w2');
      expect(find.text('Học từ này'), findsNothing);
    });
  });

  group('VocabDetailScreen — dòng "Hạn ôn" (P10-3)', () {
    testWidgets('từ đã học → hiện Hạn ôn dd/MM/yyyy đúng UTC+7', (tester) async {
      await pumpDetail(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {'w2': _storedProgress('w2')},
        ),
      );

      expect(find.text('Hạn ôn: 01/12/2026'), findsOneWidget);
      expect(find.text('Học từ này'), findsNothing);
    });

    testWidgets('biên 16:59Z → ngày VN cũ (27/11)', (tester) async {
      await pumpDetail(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {
            'w2': WordProgress(
              wordId: 'w2',
              topicId: 'family',
              stability: 5,
              difficulty: 4,
              nextReviewDate: DateTime.utc(2026, 11, 27, 16, 59),
              lastReviewDate: DateTime.utc(2026, 11, 1),
              totalReviews: 2,
              correctReviews: 2,
              state: 'review',
              lastRating: 4,
              pronunciationBestScore: 90,
              isWeak: false,
            ),
          },
        ),
      );

      expect(find.text('Hạn ôn: 27/11/2026'), findsOneWidget);
    });

    testWidgets('biên 17:00Z → ngày VN hôm sau (28/11)', (tester) async {
      await pumpDetail(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {
            'w2': WordProgress(
              wordId: 'w2',
              topicId: 'family',
              stability: 5,
              difficulty: 4,
              nextReviewDate: DateTime.utc(2026, 11, 27, 17, 0),
              lastReviewDate: DateTime.utc(2026, 11, 1),
              totalReviews: 2,
              correctReviews: 2,
              state: 'review',
              lastRating: 4,
              pronunciationBestScore: 90,
              isWeak: false,
            ),
          },
        ),
      );

      expect(find.text('Hạn ôn: 28/11/2026'), findsOneWidget);
    });

    testWidgets('từ mới (chưa progress) → không có dòng Hạn ôn, nút Học từ này là phần tử cuối', (tester) async {
      await pumpDetail(tester);

      expect(find.text('Hạn ôn:'), findsNothing);
      expect(find.text('Học từ này'), findsOneWidget);

      // Nút phải nằm DƯỚI nội dung thẻ từ (phần tử cuối của danh sách).
      final wordDy = tester.getCenter(find.text('father')).dy;
      final buttonDy = tester.getCenter(find.text('Học từ này')).dy;
      expect(buttonDy, greaterThan(wordDy));
    });

    testWidgets('đang tải progress → không hiện dòng Hạn ôn', (tester) async {
      final gated = _GatedProgressRepository()
        ..progressByWord = {'w2': _storedProgress('w2')};
      await pumpDetail(tester, progress: gated, settle: false);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Hạn ôn:'), findsNothing);

      gated.gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Hạn ôn: 01/12/2026'), findsOneWidget);
    });

    testWidgets('lỗi đọc progress → không hiện dòng Hạn ôn, màn không crash', (tester) async {
      await pumpDetail(
        tester,
        progress: FakeProgressRepository(errorToThrow: Exception('boom')),
      );

      expect(find.text('Hạn ôn:'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });


  group('VocabDetailScreen — nút Luyện phát âm', () {
    testWidgets('từ đã học → hiện nút Luyện phát âm', (tester) async {
      await pumpDetail(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {'w2': _storedProgress('w2')},
        ),
      );
      expect(find.text('Luyện phát âm'), findsOneWidget);
    });

    testWidgets('từ mới → không hiện nút Luyện phát âm', (tester) async {
      await pumpDetail(tester);
      expect(find.text('Luyện phát âm'), findsNothing);
    });

    testWidgets('bấm nút → điều hướng đúng route một từ', (tester) async {
      final r = await pumpDetail(
        tester,
        progress: FakeProgressRepository(
          progressByWord: {'w2': _storedProgress('w2')},
        ),
      );
      await tester.tap(find.text('Luyện phát âm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(r.state.matchedLocation, '/pronunciation/word/w2');
      expect(find.text('PRONUNCIATION_WORD'), findsOneWidget);
    });

    testWidgets('lỗi đọc progress → không hiện nút, màn không crash', (tester) async {
      await pumpDetail(
        tester,
        progress: FakeProgressRepository(errorToThrow: Exception('boom')),
      );
      expect(find.text('Luyện phát âm'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

}
