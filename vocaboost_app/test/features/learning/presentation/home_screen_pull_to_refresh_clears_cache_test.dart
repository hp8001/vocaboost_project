import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/home_goal_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/statistics/presentation/providers/stats_providers.dart';
import 'package:vocaboost_app/features/vocabulary/data/caching_vocabulary_repository.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary_repository.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_reminder.dart';
import '../../../helpers/fake_study_session_reader.dart';
import '../../../helpers/fake_study_session_sink.dart';
import '../../../helpers/fake_today_learned_reader.dart';
import '../../../helpers/fake_tts_service.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';
import '../../../helpers/pump_home.dart';

Future<void> _pumpHomeWithVocab(
  WidgetTester tester, {
  required VocabularyRepository vocab,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        currentUserProfileProvider.overrideWith(
          (ref) => Stream.value(makeHomeProfile()),
        ),
        topicRepositoryProvider.overrideWithValue(
          FakeTopicRepository(topics: [makeTopic()]),
        ),
        vocabularyRepositoryProvider.overrideWithValue(vocab),
        progressRepositoryProvider.overrideWithValue(FakeProgressRepository()),
        studySessionSinkProvider.overrideWithValue(FakeStudySessionSink()),
        nowProvider.overrideWithValue(() => defaultHomeNow),
        ttsServiceProvider.overrideWithValue(FakeTtsService()),
        todayLearnedReaderProvider.overrideWithValue(FakeTodayLearnedReader()),
        studySessionReaderProvider.overrideWithValue(
          FakeStudySessionReader(firstSessionDate: null),
        ),
        reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
        reminderCoordinatorProvider.overrideWithValue(FakeReminderCoordinator()),
        remindersEnabledProvider.overrideWith(() => ConstRemindersEnabled(true)),
        reminderPermissionAskedProvider.overrideWith(
          () => ConstReminderPermissionAsked(true),
        ),
      ],
      child: MaterialApp.router(routerConfig: homeRouter()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  group('P17b: kéo để làm mới Home xóa cache fetchAllActive', () {
    testWidgets('repo là CachingVocabularyRepository → refresh gọi lại fetchAllActive thật',
        (tester) async {
      final innerVocab = FakeVocabularyRepository(
        vocabularies: [makeVocabulary()],
      );
      final cachedVocab = CachingVocabularyRepository(
        inner: innerVocab,
        ttl: const Duration(minutes: 5),
        now: () => defaultHomeNow,
      );

      await _pumpHomeWithVocab(tester, vocab: cachedVocab);

      final beforeRefresh = innerVocab.fetchAllActiveCalls;
      expect(beforeRefresh, greaterThanOrEqualTo(1));

      // Kéo để làm mới (RefreshIndicator).
      await tester.fling(
        find.byType(SingleChildScrollView),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();

      expect(innerVocab.fetchAllActiveCalls, greaterThan(beforeRefresh));
    });

    testWidgets('repo không phải VocabularyCache (fake cũ) → refresh không crash',
        (tester) async {
      await _pumpHomeWithVocab(
        tester,
        vocab: FakeVocabularyRepository(vocabularies: [makeVocabulary()]),
      );

      await tester.fling(
        find.byType(SingleChildScrollView),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
