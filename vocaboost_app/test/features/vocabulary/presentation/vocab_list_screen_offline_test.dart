import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/topic_list_screen.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/screens/vocab_list_screen.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

const _offlineMessage = 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.';

void main() {
  group('VocabListScreen — offline', () {
    testWidgets('hiện thông điệp offline + Thử lại; Thử lại hoạt động', (tester) async {
      final fakeTopics = FakeTopicRepository(topics: [makeTopic()]);
      final fakeVocab = FakeVocabularyRepository(
        errorToThrow: const OfflineDataUnavailableException(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            topicRepositoryProvider.overrideWithValue(fakeTopics),
            vocabularyRepositoryProvider.overrideWithValue(fakeVocab),
          ],
          child: const MaterialApp(home: VocabListScreen(topicId: 'family')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(_offlineMessage), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);

      // Phục hồi dữ liệu rồi bấm Thử lại → danh sách hiện ra.
      fakeVocab.errorToThrow = null;
      fakeVocab.vocabularies = [
        makeVocabulary(word: 'mother'),
        makeVocabulary(id: 'w2', word: 'father'),
      ];

      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();

      expect(find.text('mother'), findsOneWidget);
      expect(find.text('father'), findsOneWidget);
      expect(find.text(_offlineMessage), findsNothing);
    });
  });

  group('TopicListScreen — offline', () {
    testWidgets('hiện thông điệp offline + Thử lại; Thử lại hoạt động', (tester) async {
      final fakeTopics = FakeTopicRepository(
        errorToThrow: const OfflineDataUnavailableException(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            topicRepositoryProvider.overrideWithValue(fakeTopics),
            vocabularyRepositoryProvider.overrideWithValue(FakeVocabularyRepository()),
            progressRepositoryProvider.overrideWithValue(FakeProgressRepository()),
          ],
          child: const MaterialApp(home: TopicListScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(_offlineMessage), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);

      fakeTopics.errorToThrow = null;
      fakeTopics.topics = [makeTopic(nameVi: 'Gia đình')];

      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();

      expect(find.text('Gia đình'), findsOneWidget);
    });
  });
}
