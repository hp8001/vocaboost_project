import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/screens/home_screen.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('Home: bấm Nghe và gõ → /quiz/listen', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: '/quiz/listen',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('LISTEN'))),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value('u1')),
          vocabularyRepositoryProvider.overrideWithValue(
            FakeVocabularyRepository(
              vocabularies: [makeVocabulary(id: 'w1', word: 'mother')],
            ),
          ),
          progressRepositoryProvider.overrideWithValue(FakeProgressRepository()),
          studySessionSinkProvider.overrideWithValue(FakeStudySessionSink()),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 20, 8, 0)),
          ttsServiceProvider.overrideWithValue(FakeTtsService()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await settle(tester);

    expect(find.text('Nghe và gõ'), findsOneWidget);
    await tester.tap(find.text('Nghe và gõ'));
    await settle(tester);
    await settle(tester);

    expect(router.state.matchedLocation, '/quiz/listen');
  });
}
