import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/flashcard_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Future<void> pumpScreen(
  WidgetTester tester, {
  FakeVocabularyRepository? vocab,
  FakeProgressRepository? progress,
  FakeStudySessionSink? sink,
  FakeTtsService? tts,
}) async {
  final router = GoRouter(
    initialLocation: '/learn/family',
    routes: [
      GoRoute(
        path: '/learn/:topicId',
        builder: (context, state) => const FlashcardScreen(topicId: 'family'),
      ),
      GoRoute(
        path: '/topics/:topicId',
        builder: (context, state) =>
            const Scaffold(body: Center(child: Text('TOPICS'))),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        vocabularyRepositoryProvider.overrideWithValue(
          vocab ??
              FakeVocabularyRepository(
                vocabularies: [
                  makeVocabulary(id: 'w1', word: 'mother'),
                  makeVocabulary(id: 'w2', word: 'father'),
                ],
              ),
        ),
        progressRepositoryProvider.overrideWithValue(
          progress ?? FakeProgressRepository(),
        ),
        studySessionSinkProvider.overrideWithValue(
          sink ?? FakeStudySessionSink(),
        ),
        nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 20, 8, 0)),
        ttsServiceProvider.overrideWithValue(tts ?? FakeTtsService()),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(topics: [makeTopic(nameVi: 'Gia đình')]),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
}

/// Tránh pumpAndSettle khi còn spinner/animation (vô hạn).
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Lật thẻ: pump 1 frame để animation khởi động, rồi pump đủ thời lượng.
Future<void> settleFlip(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  testWidgets('mặt trước: từ lớn, hint lật thẻ, đếm k/N, chưa có nút rating',
      (tester) async {
    await pumpScreen(tester);
    await settle(tester);

    expect(find.text('mother'), findsOneWidget);
    expect(find.text('Chạm để lật thẻ'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('Tốt'), findsNothing);
    expect(find.text('Dễ'), findsNothing);
  });

  testWidgets('chạm lật → mặt sau hiện IPA/từ loại/nghĩa/ví dụ + 4 nút rating',
      (tester) async {
    await pumpScreen(tester);
    await settle(tester);

    await tester.tap(find.text('mother'));
    await settleFlip(tester);

    expect(find.text('Chạm để lật thẻ'), findsNothing);
    expect(find.text('/ˈmʌðər/'), findsOneWidget);
    expect(find.text('danh từ'), findsOneWidget);
    expect(find.text('mẹ'), findsOneWidget);
    expect(find.text('My mother cooks dinner.'), findsOneWidget);
    expect(find.text('Mẹ tôi nấu bữa tối.'), findsOneWidget);
    expect(find.text('Học lại'), findsOneWidget);
    expect(find.text('Khó'), findsOneWidget);
    expect(find.text('Tốt'), findsOneWidget);
    expect(find.text('Dễ'), findsOneWidget);
  });

  testWidgets('nút loa phát âm từ hiện tại', (tester) async {
    final tts = FakeTtsService();
    await pumpScreen(tester, tts: tts);
    await settle(tester);

    await tester.tap(find.byIcon(Icons.volume_up_outlined).first);
    expect(tts.spoken, ['mother']);
  });

  testWidgets('hoàn thành phiên → thẻ tổng kết + Xong quay lại /topics/:topicId',
      (tester) async {
    final sink = FakeStudySessionSink();
    await pumpScreen(tester, sink: sink);
    await settle(tester);

    await tester.tap(find.text('mother'));
    await settleFlip(tester);
    await tester.tap(find.text('Tốt'));
    await settleFlip(tester);

    await tester.tap(find.text('father'));
    await settleFlip(tester);
    await tester.tap(find.text('Dễ'));
    await settleFlip(tester);

    expect(find.text('Hoàn thành phiên học'), findsOneWidget);
    expect(find.text('Từ đã học'), findsOneWidget);
    expect(sink.accepted, hasLength(1));
    expect(sink.accepted.single.wordsStudied, 2);
    expect(sink.accepted.single.correctCount, 2);

    await tester.tap(find.text('Xong'));
    await settle(tester);
    expect(find.text('TOPICS'), findsOneWidget);
  });

  testWidgets('thoát giữa chừng bằng nút quay lại đẩy summary một lần',
      (tester) async {
    final sink = FakeStudySessionSink();
    await pumpScreen(tester, sink: sink);
    await settle(tester);

    await tester.tap(find.text('mother'));
    await settleFlip(tester);
    await tester.tap(find.text('Khó'));
    await settleFlip(tester);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester);
    expect(sink.accepted, hasLength(1));
    expect(sink.accepted.single.wordsStudied, 1);
    expect(sink.accepted.single.correctCount, 1);
  });

  testWidgets('lỗi OfflineDataUnavailableException → thông điệp offline + Thử lại',
      (tester) async {
    final vocab = FakeVocabularyRepository(
      errorToThrow: const OfflineDataUnavailableException(),
      vocabularies: [
        makeVocabulary(id: 'w1', word: 'mother'),
      ],
    );
    await pumpScreen(tester, vocab: vocab);
    await settle(tester);

    expect(
      find.text('Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'),
      findsOneWidget,
    );
    expect(find.text('Thử lại'), findsOneWidget);

    vocab.errorToThrow = null;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    await settle(tester);
    expect(find.text('mother'), findsOneWidget);
  });
}
