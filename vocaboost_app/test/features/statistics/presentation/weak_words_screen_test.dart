import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/statistics/presentation/screens/weak_words_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/vocab_detail_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';
import '../../../helpers/pump_home.dart';

final defaultWeakNow = DateTime.utc(2026, 11, 20, 8, 0);

WordProgress _weakProgress(
  String wordId, {
  double difficulty = 8.0,
  DateTime? nextReviewDate,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3,
      difficulty: difficulty,
      nextReviewDate: nextReviewDate ?? DateTime.utc(2026, 12, 10),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: 4,
      correctReviews: 1,
      state: 'review',
      lastRating: 1,
      pronunciationBestScore: 0,
      isWeak: true,
    );

({FakeProgressRepository progress, FakeVocabularyRepository vocab, FakeTopicRepository topics}) richWeak() {
  final progress = FakeProgressRepository(progressByWord: {
    'w1': _weakProgress('w1',
        difficulty: 8.2, nextReviewDate: DateTime.utc(2026, 12, 1)),
    'w2': _weakProgress('w2',
        difficulty: 7.5, nextReviewDate: DateTime.utc(2026, 11, 19)),
    'w3': _weakProgress('w3',
        difficulty: 9.1, nextReviewDate: DateTime.utc(2026, 12, 15)),
  });
  final vocab = FakeVocabularyRepository(vocabularies: [
    makeVocabulary(id: 'w1', word: 'mother', topicId: 'family'),
    makeVocabulary(id: 'w2', word: 'apple', topicId: 'family'),
    makeVocabulary(id: 'w3', word: 'zebra', topicId: 'family'),
  ]);
  final topics = FakeTopicRepository(topics: [
    makeTopic(id: 'family', nameVi: 'Gia đình'),
  ]);
  return (progress: progress, vocab: vocab, topics: topics);
}

Future<GoRouter> pumpWeak(
  WidgetTester tester, {
  FakeProgressRepository? progress,
  FakeVocabularyRepository? vocab,
  FakeTopicRepository? topics,
}) async {
  final r = GoRouter(
    initialLocation: '/weak',
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, _) => const Scaffold(body: Center(child: Text('HOME'))),
      ),
      GoRoute(path: '/weak', builder: (_, _) => const WeakWordsScreen()),
      GoRoute(
        path: '/topics/:topicId/vocab/:wordId',
        builder: (context, state) => VocabDetailScreen(
          topicId: state.pathParameters['topicId']!,
          wordId: state.pathParameters['wordId']!,
          vocabulary: state.extra as Vocabulary?,
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(makeHomeProfile()),
        ),
        topicRepositoryProvider.overrideWithValue(topics ?? FakeTopicRepository()),
        vocabularyRepositoryProvider.overrideWithValue(vocab ?? FakeVocabularyRepository()),
        progressRepositoryProvider.overrideWithValue(progress ?? FakeProgressRepository()),
        studySessionSinkProvider.overrideWithValue(FakeStudySessionSink()),
        nowProvider.overrideWithValue(() => defaultWeakNow),
        ttsServiceProvider.overrideWithValue(FakeTtsService()),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return r;
}

Future<void> selectSort(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pump();
}

void main() {
  group('WeakWordsScreen', () {
    testWidgets('hiển thị trailing "N từ" và danh sách từ yếu (sort mặc định A–Z)', (tester) async {
      final data = richWeak();
      await pumpWeak(tester,
          progress: data.progress, vocab: data.vocab, topics: data.topics);

      expect(find.text('3 từ'), findsOneWidget);
      expect(find.text('apple'), findsOneWidget);
      expect(find.text('mother'), findsOneWidget);
      expect(find.text('zebra'), findsOneWidget);

      double dy(String s) => tester.getCenter(find.text(s)).dy;
      expect(dy('apple'), lessThan(dy('mother')));
      expect(dy('mother'), lessThan(dy('zebra')));
    });

    testWidgets('4 chip đổi đúng thứ tự dòng', (tester) async {
      final data = richWeak();
      await pumpWeak(tester,
          progress: data.progress, vocab: data.vocab, topics: data.topics);

      double dy(String s) => tester.getCenter(find.text(s)).dy;

      // Tất cả (mặc định): A–Z.
      expect(dy('apple'), lessThan(dy('mother')));
      expect(dy('mother'), lessThan(dy('zebra')));

      // Mức yếu: thấp → cao: apple 7,5 < mother 8,2 < zebra 9,1.
      await selectSort(tester, 'Mức yếu: thấp → cao');
      expect(dy('apple'), lessThan(dy('mother')));
      expect(dy('mother'), lessThan(dy('zebra')));

      // Mức yếu: cao → thấp: zebra > mother > apple.
      await selectSort(tester, 'Mức yếu: cao → thấp');
      expect(dy('zebra'), lessThan(dy('mother')));
      expect(dy('mother'), lessThan(dy('apple')));

      // Hạn ôn gần nhất: apple quá hạn (19/11) < mother (01/12) < zebra (15/12).
      await selectSort(tester, 'Hạn ôn gần nhất');
      expect(dy('apple'), lessThan(dy('mother')));
      expect(dy('mother'), lessThan(dy('zebra')));
    });

    testWidgets('chip phải theo kiểu sắp xếp: Đến hạn / ngày hạn ôn', (tester) async {
      final data = richWeak();
      await pumpWeak(tester,
          progress: data.progress, vocab: data.vocab, topics: data.topics);

      // Mặc định: Mức yếu <difficulty 1 chữ số thập phân, dấu phẩy>.
      expect(find.text('Mức yếu 7,5'), findsOneWidget);
      expect(find.text('Mức yếu 8,2'), findsOneWidget);
      expect(find.text('Mức yếu 9,1'), findsOneWidget);
      expect(find.text('Đến hạn'), findsNothing);

      await selectSort(tester, 'Hạn ôn gần nhất');

      expect(find.text('Đến hạn'), findsOneWidget); // apple quá hạn
      expect(find.text('01/12/2026'), findsOneWidget); // mother
      expect(find.text('15/12/2026'), findsOneWidget); // zebra
      expect(find.text('Mức yếu 8,2'), findsNothing);
    });

    testWidgets('trạng thái rỗng', (tester) async {
      await pumpWeak(tester);

      expect(
        find.text('Bạn chưa có từ yếu nào. Cứ tiếp tục ôn tập nhé!'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('lỗi + Thử lại tải lại', (tester) async {
      final data = richWeak();
      data.progress.errorToThrow = Exception('boom');
      await pumpWeak(tester,
          progress: data.progress, vocab: data.vocab, topics: data.topics);

      expect(find.text('Không thể tải danh sách từ yếu.'), findsOneWidget);

      data.progress.errorToThrow = null;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();

      expect(find.text('Không thể tải danh sách từ yếu.'), findsNothing);
      expect(find.text('apple'), findsOneWidget);
    });

    testWidgets('không overflow ở 360×640 textScale 1.3', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final data = richWeak();
      await pumpWeak(tester,
          progress: data.progress, vocab: data.vocab, topics: data.topics);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('bấm dòng → /topics/<topicId>/vocab/<wordId> kèm extra + chi tiết hiển thị đúng từ', (tester) async {
      final data = richWeak();
      final r = await pumpWeak(tester,
          progress: data.progress, vocab: data.vocab, topics: data.topics);

      await tester.tap(find.text('mother'));
      await tester.pumpAndSettle();

      expect(r.state.matchedLocation, '/topics/family/vocab/w1');
      expect(find.text('mother'), findsOneWidget);
      // Từ đã học → chi tiết hiện dòng 'Hạn ôn' đúng progress của từ này.
      expect(find.text('Hạn ôn: 01/12/2026'), findsOneWidget);
      expect(find.text('Học từ này'), findsNothing);
    });

    testWidgets('back quay về /home', (tester) async {
      final data = richWeak();
      final r = await pumpWeak(tester,
          progress: data.progress, vocab: data.vocab, topics: data.topics);

      await tester.tap(find.byKey(const Key('weakWordsBackButton')));
      await tester.pumpAndSettle();

      expect(r.state.matchedLocation, '/home');
    });
  });
}
