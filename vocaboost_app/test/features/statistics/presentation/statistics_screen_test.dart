import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/statistics/presentation/providers/stats_providers.dart';
import 'package:vocaboost_app/features/statistics/presentation/screens/statistics_screen.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_reader.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';
import '../../../helpers/pump_home.dart';

WordProgress _progress(
  String wordId, {
  String topicId = 'family',
  int totalReviews = 1,
  int correctReviews = 1,
  double pronunciationBestScore = 0,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3,
      difficulty: 5,
      nextReviewDate: DateTime.utc(2026, 12, 1),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: totalReviews,
      correctReviews: correctReviews,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: pronunciationBestScore,
      isWeak: false,
    );

({FakeStudySessionReader reader, FakeProgressRepository progress, FakeVocabularyRepository vocab, FakeTopicRepository topics}) richData() {
  final reader = FakeStudySessionReader(
    sessions: [
      makeStudySession(DateTime.utc(2026, 11, 20, 2, 0), type: 'learn'),
      makeStudySession(DateTime.utc(2026, 11, 20, 3, 0), type: 'review'),
    ],
    firstSessionDate: DateTime.utc(2026, 11, 1),
  );
  final progress = FakeProgressRepository(progressByWord: {
    'w1': _progress('w1', totalReviews: 2, correctReviews: 1),
    'w2': _progress('w2', topicId: 'travel', totalReviews: 3, correctReviews: 3),
  });
  final vocab = FakeVocabularyRepository(vocabularies: [
    makeVocabulary(id: 'w1', topicId: 'family'),
    makeVocabulary(id: 'w2', topicId: 'travel'),
  ]);
  final topics = FakeTopicRepository(topics: [
    makeTopic(id: 'family', nameVi: 'Gia đình'),
    makeTopic(id: 'travel', nameVi: 'Du lịch'),
  ]);
  return (reader: reader, progress: progress, vocab: vocab, topics: topics);
}

Future<void> pumpStats(
  WidgetTester tester, {
  FakeStudySessionReader? reader,
  FakeProgressRepository? progress,
  FakeVocabularyRepository? vocab,
  FakeTopicRepository? topics,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        currentUserProfileProvider.overrideWith((ref) => Stream.value(makeHomeProfile())),
        studySessionReaderProvider.overrideWithValue(
          reader ??
              FakeStudySessionReader(firstSessionDate: DateTime.utc(2026, 11, 1)),
        ),
        progressRepositoryProvider.overrideWithValue(progress ?? FakeProgressRepository()),
        vocabularyRepositoryProvider.overrideWithValue(vocab ?? FakeVocabularyRepository()),
        topicRepositoryProvider.overrideWithValue(topics ?? FakeTopicRepository()),
        nowProvider.overrideWithValue(() => defaultHomeNow),
      ],
      child: const MaterialApp(home: StatisticsScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('hiển thị đủ khối thống kê (chart, accuracy, phát âm, dự báo)', (tester) async {
    final data = richData();
    await pumpStats(
      tester,
      reader: data.reader,
      progress: data.progress,
      vocab: data.vocab,
      topics: data.topics,
    );

    expect(find.text('Thống kê'), findsOneWidget);
    expect(find.text('7 ngày'), findsOneWidget);
    expect(find.text('30 ngày'), findsOneWidget);
    expect(find.text('Số từ học theo ngày'), findsOneWidget);
    expect(find.text('Học mới'), findsOneWidget);
    expect(find.text('Ôn tập'), findsOneWidget);
    expect(find.text('Độ chính xác theo chủ đề'), findsOneWidget);
    expect(find.text('Gia đình'), findsOneWidget);
    expect(find.text('Du lịch'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Điểm phát âm trung bình'), findsOneWidget);
    expect(find.text('Dự báo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chuyển 7 ↔ 30 ngày không đọc lại (chỉ cắt dữ liệu đã đọc)', (tester) async {
    final data = richData();
    await pumpStats(
      tester,
      reader: data.reader,
      progress: data.progress,
      vocab: data.vocab,
      topics: data.topics,
    );

    expect(data.reader.fetchSinceCalls, 1);
    // Nhãn 30 ngày (mỗi 5 ngày) chưa xuất hiện ở cửa sổ 7 ngày.
    expect(find.text('01/11'), findsNothing);

    await tester.tap(find.text('30 ngày'));
    await tester.pumpAndSettle();

    expect(data.reader.fetchSinceCalls, 1); // KHÔNG đọc lại
    expect(find.text('01/11'), findsOneWidget);
  });

  testWidgets('trạng thái rỗng', (tester) async {
    final reader = FakeStudySessionReader(firstSessionDate: null);
    await pumpStats(tester, reader: reader);

    expect(find.text('Chưa có dữ liệu học, hãy học vài từ trước'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trạng thái lỗi + Thử lại tải lại', (tester) async {
    final data = richData();
    data.reader.errorToThrow = Exception('boom');
    await pumpStats(
      tester,
      reader: data.reader,
      progress: data.progress,
      vocab: data.vocab,
      topics: data.topics,
    );

    expect(find.text('Không thể tải thống kê.'), findsOneWidget);

    data.reader.errorToThrow = null;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();

    expect(find.text('Không thể tải thống kê.'), findsNothing);
    expect(find.text('Dự báo'), findsOneWidget);
  });

  testWidgets('dự báo Completed', (tester) async {
    final data = richData(); // learned = 2 = target = 2
    await pumpStats(
      tester,
      reader: data.reader,
      progress: data.progress,
      vocab: data.vocab,
      topics: data.topics,
    );

    expect(find.text('Bạn đã học hết toàn bộ từ vựng'), findsOneWidget);
  });

  testWidgets('dự báo Estimate (khoảng N ngày nữa)', (tester) async {
    final reader = FakeStudySessionReader(
      firstSessionDate: DateTime.utc(2026, 11, 19, 8, 0), // hôm qua
    );
    final progress = FakeProgressRepository(progressByWord: {
      'w1': _progress('w1'),
    });
    final vocab = FakeVocabularyRepository(vocabularies: [
      for (var i = 1; i <= 10; i++)
        makeVocabulary(id: 'w$i', topicId: 'family'),
    ]);
    final topics = FakeTopicRepository(topics: [makeTopic(id: 'family')]);

    await pumpStats(tester, reader: reader, progress: progress, vocab: vocab, topics: topics);

    expect(find.textContaining('Dự kiến học hết 9 từ còn lại'), findsOneWidget);
    expect(find.textContaining('ngày nữa'), findsOneWidget);
  });

  testWidgets('dự báo NotEnoughData', (tester) async {
    // Có lịch sử phiên nhưng chưa có tiến độ → không empty, dự báo chưa đủ.
    final reader = FakeStudySessionReader(
      firstSessionDate: DateTime.utc(2026, 11, 5),
    );
    await pumpStats(tester, reader: reader);

    expect(find.text('Chưa đủ dữ liệu để dự báo'), findsOneWidget);
  });

  testWidgets('dự báo isFarFuture (hơn 1 năm nữa)', (tester) async {
    final reader = FakeStudySessionReader(
      firstSessionDate: DateTime.utc(2023, 1, 1),
    );
    final progress = FakeProgressRepository(progressByWord: {
      'w1': _progress('w1'),
    });
    final vocab = FakeVocabularyRepository(vocabularies: [
      for (var i = 1; i <= 10; i++)
        makeVocabulary(id: 'w$i', topicId: 'family'),
    ]);
    final topics = FakeTopicRepository(topics: [makeTopic(id: 'family')]);

    await pumpStats(tester, reader: reader, progress: progress, vocab: vocab, topics: topics);

    expect(find.textContaining('hơn 1 năm nữa'), findsOneWidget);
  });

  testWidgets('phát âm chưa luyện → Chưa luyện phát âm', (tester) async {
    final reader = FakeStudySessionReader(
      firstSessionDate: DateTime.utc(2026, 11, 1),
    );
    final progress = FakeProgressRepository(progressByWord: {
      'w1': _progress('w1', pronunciationBestScore: 0),
    });
    final data = richData();

    await pumpStats(tester, reader: reader, progress: progress, vocab: data.vocab, topics: data.topics);

    expect(find.text('Chưa luyện phát âm'), findsOneWidget);
  });

  testWidgets('không overflow ở 360×640 textScale 1.3', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final data = richData();
    final topics = FakeTopicRepository(topics: [
      makeTopic(id: 'family', nameVi: 'Gia đình'),
      makeTopic(id: 'food', nameVi: 'Đồ ăn & thức uống'),
      makeTopic(id: 'travel', nameVi: 'Du lịch'),
    ]);
    await pumpStats(
      tester,
      reader: data.reader,
      progress: data.progress,
      vocab: data.vocab,
      topics: topics,
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('nút back quay về /home', (tester) async {
    final data = richData();
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Center(child: Text('HOME'))),
        ),
        GoRoute(path: '/stats', builder: (_, _) => const StatisticsScreen()),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value('u1')),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(makeHomeProfile())),
          studySessionReaderProvider.overrideWithValue(data.reader),
          progressRepositoryProvider.overrideWithValue(data.progress),
          vocabularyRepositoryProvider.overrideWithValue(data.vocab),
          topicRepositoryProvider.overrideWithValue(data.topics),
          nowProvider.overrideWithValue(() => defaultHomeNow),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    router.push('/stats');
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, '/stats');

    await tester.tap(find.byKey(const Key('statsBackButton')));
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, '/home');
  });


}
