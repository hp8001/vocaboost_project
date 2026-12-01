import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/topic_list_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';
import '../../../helpers/pump_home.dart'; // navTab

void main() {
  testWidgets('TopicListScreen: tab Xếp hạng → /leaderboard', (tester) async {
    final router = GoRouter(
      initialLocation: '/topics',
      routes: [
        GoRoute(path: '/topics', builder: (_, _) => const TopicListScreen()),
        GoRoute(
          path: '/leaderboard',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('LEADERBOARD'))),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => Stream.value('u1')),
          topicRepositoryProvider.overrideWithValue(
            FakeTopicRepository(topics: [makeTopic(totalWords: 10)]),
          ),
          vocabularyRepositoryProvider.overrideWithValue(
            FakeVocabularyRepository(),
          ),
          progressRepositoryProvider.overrideWithValue(FakeProgressRepository()),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 11, 20, 8, 0)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(navTab('Xếp hạng'));
    await tester.pumpAndSettle();

    expect(router.state.matchedLocation, '/leaderboard');
    expect(find.text('LEADERBOARD'), findsOneWidget);
  });
}
