import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/services/language_detection_service.dart';
import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/quiz_engine.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/home_goal_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/quiz_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/flashcard_screen.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/home_screen.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/quiz_fill_screen.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/quiz_listening_screen.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/quiz_screen.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/review_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/statistics/presentation/providers/stats_providers.dart';

import '../../../helpers/fake_language_detection_service.dart';
import '../../../helpers/fake_study_session_reader.dart';
import '../../../helpers/fake_today_learned_reader.dart';
import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';
import '../../../helpers/pump_home.dart';

/// P8-3 bug: sau khi quay về Home từ các route làm thay đổi tiến độ (/review,
/// /learn, /quiz/*), "số từ đến hạn" / gợi ý không cập nhật khi save còn
/// chậm. Nguyên nhân: Home invalidate homeOverviewProvider NGAY khi pop, trong
/// khi repo.save() là fire-and-forget (unawaited) → fetchAll chạy trước khi
/// write commit → thấy dữ liệu cũ.
///
/// Fake này mô phỏng đúng hành vi Firestore: save() chỉ "commit" (cập nhật
/// progressByWord) sau khi gate được mở.

class _GateCommitProgressRepository extends FakeProgressRepository {
  _GateCommitProgressRepository({super.progressByWord}) {
    saveGate = Completer<void>();
  }

  void releaseSave() => saveGate!.complete();

  @override
  Future<void> save({required String uid, required WordProgress progress}) async {
    saveStarted = true;
    final gate = saveGate;
    if (gate != null) await gate.future;
    final e = saveErrorToThrow;
    if (e != null) throw e;
    // Mô phỏng write đã commit: dữ liệu mới xuất hiện trong fetchAll/fetchDue.
    progressByWord = {...progressByWord, progress.wordId: progress};
    saved.add(progress);
  }
}

WordProgress _dueProgress(String wordId) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 11, 19, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      totalReviews: 3,
      correctReviews: 1,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: false,
      lastPronunciationConfidence: 0.9,
    );

WordProgress _learnedProgress(
  String wordId,
  String topicId, {
  required int correct,
  required int total,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 11, 25, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 22, 8, 0),
      totalReviews: total,
      correctReviews: correct,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80.0,
      isWeak: false,
    );

List<Vocabulary> _familyWords() => [
      makeVocabulary(id: 'w1'),
      makeVocabulary(id: 'w2', word: 'father'),
      makeVocabulary(id: 'w3', word: 'sister'),
      makeVocabulary(id: 'w4', word: 'grandma'),
    ];

/// Bộ từ quiz có NGHĨA khác nhau — bắt buộc cho Trắc nghiệm (cần nhiễu phân
/// biệt theo meaning; `makeVocabulary` hardcode meaning 'mẹ' cho mọi từ).
Vocabulary _quizVocab({
  required String id,
  required String word,
  required String meaning,
}) =>
    Vocabulary(
      id: id,
      word: word,
      meaning: meaning,
      ipa: '/ipa/',
      exampleEn: '',
      exampleVi: '',
      topicId: 'family',
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: true,
    );

List<Vocabulary> _quizVocabs() => [
      _quizVocab(id: 'w1', word: 'mother', meaning: 'mẹ'),
      _quizVocab(id: 'w2', word: 'father', meaning: 'bố'),
      _quizVocab(id: 'w3', word: 'sister', meaning: 'chị gái'),
      _quizVocab(id: 'w4', word: 'grandma', meaning: 'bà'),
    ];

String _dueCount(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('homeDueCount'))).data!;

Future<void> _pumpHome(
  WidgetTester tester, {
  required GoRouter router,
  required FakeProgressRepository progress,
  required FakeVocabularyRepository vocab,
  required FakeTopicRepository topics,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(makeHomeProfile()),
        ),
        topicRepositoryProvider.overrideWithValue(topics),
        vocabularyRepositoryProvider.overrideWithValue(vocab),
        progressRepositoryProvider.overrideWithValue(progress),
        studySessionSinkProvider.overrideWithValue(FakeStudySessionSink()),
        nowProvider.overrideWithValue(() => defaultHomeNow),
        ttsServiceProvider.overrideWithValue(FakeTtsService()),
        todayLearnedReaderProvider.overrideWithValue(FakeTodayLearnedReader()),
        studySessionReaderProvider.overrideWithValue(
          FakeStudySessionReader(firstSessionDate: null),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _pumpHomeWithQuizOverrides(
  WidgetTester tester, {
  required GoRouter router,
  required FakeProgressRepository progress,
  required FakeVocabularyRepository vocab,
  required FakeTopicRepository topics,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(makeHomeProfile()),
        ),
        topicRepositoryProvider.overrideWithValue(topics),
        vocabularyRepositoryProvider.overrideWithValue(vocab),
        progressRepositoryProvider.overrideWithValue(progress),
        studySessionSinkProvider.overrideWithValue(FakeStudySessionSink()),
        nowProvider.overrideWithValue(() => defaultHomeNow),
        ttsServiceProvider.overrideWithValue(FakeTtsService()),
        quizRandomProvider.overrideWithValue(math.Random(42)),
        languageDetectionServiceProvider
            .overrideWithValue(FakeLanguageDetectionService()),
        todayLearnedReaderProvider.overrideWithValue(FakeTodayLearnedReader()),
        studySessionReaderProvider.overrideWithValue(
          FakeStudySessionReader(firstSessionDate: null),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _exitSession(WidgetTester tester, GoRouter router) async {
  await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(router.state.matchedLocation, '/home');
}

void main() {
  group('P8-3 refresh khi quay về (save chậm)', () {
    testWidgets('Review: ôn 1 từ → thoát → số đến hạn giảm sau khi save commit',
        (tester) async {
      final progressRepo = _GateCommitProgressRepository(progressByWord: {
        'w1': _dueProgress('w1'),
        'w2': _dueProgress('w2'),
      });
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          GoRoute(path: '/review', builder: (_, _) => const ReviewScreen()),
        ],
      );

      await _pumpHome(
        tester,
        router: router,
        progress: progressRepo,
        vocab: FakeVocabularyRepository(vocabularies: _familyWords()),
        topics: FakeTopicRepository(
          topics: [makeTopic(id: 'family', totalWords: 4)],
        ),
      );
      expect(_dueCount(tester), '2');

      await tester.tap(find.text('Bắt đầu ôn'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/review');

      await tester.tap(find.text('mother'));
      await tester.pump();
      await tester.tap(find.text('Tốt'));
      await tester.pump();

      await _exitSession(tester, router);

      // Save chưa commit => Home đọc lại vẫn thấy 2 (BUG: cần refresh sau commit).
      expect(_dueCount(tester), '2');

      progressRepo.releaseSave();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(_dueCount(tester), '1');
    });

    testWidgets('Learn: học 1 từ mới → thoát → thứ tự gợi ý đổi sau khi save commit',
        (tester) async {
      // family: w1 đã học (correct 0/1 → rate 0.0), w2 mới.
      // travel: t1 đã học (correct 2/5 → rate 0.4).
      // → suggestion ban đầu: [family, travel].
      final progressRepo = _GateCommitProgressRepository(progressByWord: {
        'w1': _learnedProgress('w1', 'family', correct: 0, total: 1),
        't1': _learnedProgress('t1', 'travel', correct: 2, total: 5),
      });
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '/learn/:topicId',
            builder: (_, _) => const FlashcardScreen(topicId: 'family'),
          ),
        ],
      );

      await _pumpHome(
        tester,
        router: router,
        progress: progressRepo,
        vocab: FakeVocabularyRepository(
          vocabularies: [
            makeVocabulary(id: 'w1'),
            makeVocabulary(id: 'w2', word: 'father'),
            makeVocabulary(id: 't1', word: 'travel', topicId: 'travel'),
          ],
        ),
        topics: FakeTopicRepository(
          topics: [
            makeTopic(id: 'family', totalWords: 2),
            makeTopic(id: 'travel', nameVi: 'Du lịch', totalWords: 1, order: 2),
          ],
        ),
      );
      expect(
        tester.getTopLeft(find.text('Gia đình')).dx <
            tester.getTopLeft(find.text('Du lịch')).dx,
        isTrue,
      );

      // Vào /learn/family qua nút "Học ngay" trong card family.
      // Card có thể nằm thấp (dưới bottom nav) → cuộn vào vùng nhìn thấy trước.
      final learnButton = find.descendant(
        of: find.byKey(const Key('homeSuggestionCard_family')),
        matching: find.text('Học ngay'),
      );
      await tester.ensureVisible(learnButton);
      await tester.pumpAndSettle();
      await tester.tap(learnButton);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/learn/family');

      // Học từ mới w2 (father): flip + rate Tốt → save(w2) bị gate chặn.
      await tester.tap(find.text('father'));
      await tester.pump();
      await tester.tap(find.text('Tốt'));
      await tester.pump();

      await _exitSession(tester, router);

      // Save chưa commit => order vẫn [family, travel] (BUG: chưa refresh đúng).
      expect(
        tester.getTopLeft(find.text('Gia đình')).dx <
            tester.getTopLeft(find.text('Du lịch')).dx,
        isTrue,
      );

      // Sau khi commit + Home retry: family rate = (0+1)/(1+1)=0.5 > travel 0.4
      // → travel xếp trước.
      progressRepo.releaseSave();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Du lịch')).dx <
            tester.getTopLeft(find.text('Gia đình')).dx,
        isTrue,
      );
    });

    testWidgets('Quiz MC: trả lời 1 câu → thoát → số đến hạn giảm sau khi save commit',
        (tester) async {
      final progressRepo = _GateCommitProgressRepository(progressByWord: {
        for (var i = 1; i <= 4; i++) 'w$i': _dueProgress('w$i'),
      });
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '/quiz/mc',
            builder: (_, _) => const QuizScreen(mode: QuizMode.multipleChoice),
          ),
        ],
      );

      await _pumpHomeWithQuizOverrides(
        tester,
        router: router,
        progress: progressRepo,
        vocab: FakeVocabularyRepository(vocabularies: _quizVocabs()),
        topics: FakeTopicRepository(
          topics: [makeTopic(id: 'family', totalWords: 4)],
        ),
      );
      expect(_dueCount(tester), '4');

      await tester.ensureVisible(inTempTools('Trắc nghiệm'));
      await tester.pumpAndSettle();
      await tester.tap(inTempTools('Trắc nghiệm'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/quiz/mc');

      // Chờ quiz dựng xong câu hỏi rồi mới trả lời.
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      await tester.tap(find.text('mẹ'));
      await tester.pump();

      await _exitSession(tester, router);

      expect(_dueCount(tester), '4');

      progressRepo.releaseSave();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(_dueCount(tester), '3');
    });

    testWidgets('Quiz Fill: trả lời 1 câu → thoát → số đến hạn giảm sau khi save commit',
        (tester) async {
      final progressRepo = _GateCommitProgressRepository(progressByWord: {
        for (var i = 1; i <= 4; i++) 'w$i': _dueProgress('w$i'),
      });
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          GoRoute(path: '/quiz/fill', builder: (_, _) => const QuizFillScreen()),
        ],
      );

      await _pumpHomeWithQuizOverrides(
        tester,
        router: router,
        progress: progressRepo,
        vocab: FakeVocabularyRepository(vocabularies: _quizVocabs()),
        topics: FakeTopicRepository(
          topics: [makeTopic(id: 'family', totalWords: 4)],
        ),
      );
      expect(_dueCount(tester), '4');

      await tester.ensureVisible(inTempTools('Điền từ'));
      await tester.pumpAndSettle();
      await tester.tap(inTempTools('Điền từ'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/quiz/fill');

      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      await tester.tap(find.text('Kiểm tra'));
      await tester.pumpAndSettle();

      await _exitSession(tester, router);

      expect(_dueCount(tester), '4');

      progressRepo.releaseSave();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(_dueCount(tester), '3');
    });

    testWidgets('Quiz Listen: trả lời 1 câu → thoát → số đến hạn giảm sau khi save commit',
        (tester) async {
      final progressRepo = _GateCommitProgressRepository(progressByWord: {
        for (var i = 1; i <= 4; i++) 'w$i': _dueProgress('w$i'),
      });
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '/quiz/listen',
            builder: (_, _) => const QuizListeningScreen(),
          ),
        ],
      );

      await _pumpHomeWithQuizOverrides(
        tester,
        router: router,
        progress: progressRepo,
        vocab: FakeVocabularyRepository(vocabularies: _quizVocabs()),
        topics: FakeTopicRepository(
          topics: [makeTopic(id: 'family', totalWords: 4)],
        ),
      );
      expect(_dueCount(tester), '4');

      await tester.ensureVisible(inTempTools('Nghe và gõ'));
      await tester.pumpAndSettle();
      await tester.tap(inTempTools('Nghe và gõ'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/quiz/listen');

      await tester.enterText(find.byType(TextField), 'mother');
      await tester.pump();
      await tester.tap(find.text('Kiểm tra'));
      await tester.pumpAndSettle();

      await _exitSession(tester, router);

      expect(_dueCount(tester), '4');

      progressRepo.releaseSave();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(_dueCount(tester), '3');
    });
  });
}


