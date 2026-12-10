import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/features/gamification/data/firestore_today_learned_reader.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/home_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_today_learned_reader.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';
import '../../../helpers/pump_home.dart';

class _PendingTodayLearnedReader implements TodayLearnedReader {
  _PendingTodayLearnedReader(this.gate);

  final Completer<int> gate;

  @override
  Future<int> learnedToday({required String uid, required DateTime now}) =>
      gate.future;
}

WordProgress _progress(String wordId, [String topicId = 'family']) => WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3,
      difficulty: 5,
      nextReviewDate: DateTime.utc(2026, 12, 1),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: 1,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 0,
      isWeak: false,
    );

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  group('Thẻ Mục tiêu hôm nay', () {
    testWidgets('hiện x/N từ mới (0/10 mặc định)', (tester) async {
      await pumpHome(tester);
      expect(find.byKey(const Key('homeGoalCard')), findsOneWidget);
      expect(find.text('Mục tiêu hôm nay'), findsOneWidget);
      expect(find.text('0/10'), findsOneWidget);
      expect(find.text('từ mới'), findsOneWidget);
    });

    testWidgets('đạt mục tiêu: 10/10 + thông báo đạt', (tester) async {
      await pumpHome(tester, todayLearned: FakeTodayLearnedReader(learned: 10));
      expect(find.text('10/10'), findsOneWidget);
      expect(find.text('Đã đạt mục tiêu hôm nay'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('vượt mục tiêu: 12/10 vẫn hiện + đạt', (tester) async {
      await pumpHome(tester, todayLearned: FakeTodayLearnedReader(learned: 12));
      expect(find.text('12/10'), findsOneWidget);
      expect(find.text('Đã đạt mục tiêu hôm nay'), findsOneWidget);
    });

    testWidgets('đang tải: hiện thẻ kèm spinner nhỏ (không ẩn)', (tester) async {
      final gate = Completer<int>();
      addTearDown(() => gate.complete(0));
      await pumpHome(tester, todayLearned: _PendingTodayLearnedReader(gate));
      expect(find.byKey(const Key('homeGoalCard')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('homeGoalCard')),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
    });

    testWidgets('lỗi đọc: dòng lỗi + Thử lại hoạt động', (tester) async {
      final reader = FakeTodayLearnedReader(errorToThrow: Exception('boom'));
      await pumpHome(tester, todayLearned: reader);
      expect(find.text('Không thể tải mục tiêu hôm nay.'), findsOneWidget);

      reader.errorToThrow = null;
      await tester.tap(find.text('Thử lại').first);
      await settle(tester);
      await settle(tester);
      expect(find.text('0/10'), findsOneWidget);
      expect(find.text('Không thể tải mục tiêu hôm nay.'), findsNothing);
    });

    testWidgets('hồ sơ chưa có → ẩn thẻ', (tester) async {
      await pumpHome(tester, hideProfile: true);
      expect(find.byKey(const Key('homeGoalCard')), findsNothing);
    });
  });

  group('Thẻ Dự báo tiến độ', () {
    testWidgets('tiêu đề + NotEnoughData khi chưa có dữ liệu', (tester) async {
      await pumpHome(tester, firstSessionDate: null);
      expect(find.byKey(const Key('homeForecastCard')), findsOneWidget);
      expect(find.text('Dự báo tiến độ'), findsOneWidget);
      expect(find.text('Chưa đủ dữ liệu để dự báo'), findsOneWidget);
    });

    testWidgets('Completed khi học hết', (tester) async {
      await pumpHome(
        tester,
        firstSessionDate: DateTime.utc(2026, 11, 1),
        progress: FakeProgressRepository(
          progressByWord: {'w1': _progress('w1')},
        ),
        vocab: FakeVocabularyRepository(
          vocabularies: [makeVocabulary(id: 'w1')],
        ),
        topics: FakeTopicRepository(topics: [makeTopic()]),
      );
      expect(find.text('Bạn đã học hết toàn bộ từ vựng'), findsOneWidget);
    });

    testWidgets('Estimate: hiện chuỗi còn N từ', (tester) async {
      final progress = <String, WordProgress>{};
      for (var i = 1; i <= 3; i++) {
        progress['w$i'] = _progress('w$i');
      }
      final vocab = <Vocabulary>[];
      for (var i = 1; i <= 5; i++) {
        vocab.add(makeVocabulary(id: 'w$i'));
      }
      await pumpHome(
        tester,
        firstSessionDate: DateTime.utc(2026, 11, 10),
        progress: FakeProgressRepository(progressByWord: progress),
        vocab: FakeVocabularyRepository(vocabularies: vocab),
        topics: FakeTopicRepository(topics: [makeTopic(totalWords: 5)]),
      );
      expect(find.textContaining('Dự kiến học hết 2 từ còn lại'), findsOneWidget);
    });

    testWidgets('Estimate xa: hơn 1 năm nữa', (tester) async {
      final progress = <String, WordProgress>{'w1': _progress('w1')};
      final vocab = <Vocabulary>[];
      for (var i = 1; i <= 100; i++) {
        vocab.add(makeVocabulary(id: 'w$i'));
      }
      await pumpHome(
        tester,
        firstSessionDate: DateTime.utc(2026, 11, 1),
        progress: FakeProgressRepository(progressByWord: progress),
        vocab: FakeVocabularyRepository(vocabularies: vocab),
        topics: FakeTopicRepository(topics: [makeTopic(totalWords: 100)]),
      );
      expect(find.textContaining('hơn 1 năm nữa'), findsOneWidget);
    });

    testWidgets(
        'overview lỗi → Thử lại invalidate cả 2 provider rồi đọc lại thành công',
        (tester) async {
      final progressRepo = FakeProgressRepository(errorToThrow: Exception('boom'));
      await pumpHome(
        tester,
        progress: progressRepo,
        vocab: FakeVocabularyRepository(
          vocabularies: [makeVocabulary(id: 'w1')],
        ),
        topics: FakeTopicRepository(topics: [makeTopic()]),
      );
      expect(find.text('Không thể tải dự báo.'), findsOneWidget);

      progressRepo.errorToThrow = null;
      await tester.tap(find.text('Thử lại').first);
      await settle(tester);
      await settle(tester);
      expect(find.text('Không thể tải dự báo.'), findsNothing);
      expect(find.text('Chưa đủ dữ liệu để dự báo'), findsOneWidget);
    });

    testWidgets('bấm thẻ → /stats', (tester) async {
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '/stats',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('STATS'))),
          ),
        ],
      );
      await pumpHome(tester, router: router);
      await tester.ensureVisible(find.byKey(const Key('homeForecastCard')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('homeForecastCard')));
      await settle(tester);
      await settle(tester);
      expect(router.state.matchedLocation, '/stats');
    });
  });

  group('Thứ tự khối & làm mới', () {
    testWidgets('thứ tự: due → goal → forecast → suggestions', (tester) async {
      await pumpHome(
        tester,
        vocab: FakeVocabularyRepository(
          vocabularies: [makeVocabulary(id: 'w1')],
        ),
        topics: FakeTopicRepository(topics: [makeTopic()]),
      );
      final dueDy = tester.getTopLeft(find.byKey(const Key('homeDueCard'))).dy;
      final goalDy = tester.getTopLeft(find.byKey(const Key('homeGoalCard'))).dy;
      final forecastDy =
          tester.getTopLeft(find.byKey(const Key('homeForecastCard'))).dy;
      final suggestionsDy =
          tester.getTopLeft(find.text('Chủ đề cần ôn nhất')).dy;
      expect(goalDy, greaterThan(dueDy));
      expect(forecastDy, greaterThan(goalDy));
      expect(suggestionsDy, greaterThan(forecastDy));
    });

    testWidgets('kéo để làm mới làm mới cả 2 thẻ', (tester) async {
      final reader = FakeTodayLearnedReader(learned: 3);
      await pumpHome(tester, todayLearned: reader);
      expect(find.text('3/10'), findsOneWidget);

      reader.learned = 7;
      await tester.fling(
        find.byType(SingleChildScrollView),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text('7/10'), findsOneWidget);
    });
  });
}
