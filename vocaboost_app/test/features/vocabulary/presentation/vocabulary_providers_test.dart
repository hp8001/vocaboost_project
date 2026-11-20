import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_vocabulary_repositories.dart';

void main() {
  group('autoDispose — mở lại màn hình = đọc lại', () {
    test('topicListProvider: đóng subscription (rời màn hình) → mở lại gọi lại', () async {
      final fake = FakeTopicRepository(topics: [makeTopic()]);
      final container = ProviderContainer(
        overrides: [topicRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      final sub = container.listen(topicListProvider, (_, _) {});
      await container.read(topicListProvider.future);
      expect(fake.fetchActiveTopicsCalls, 1);

      sub.close();
      await Future<void>.delayed(Duration.zero);

      await container.read(topicListProvider.future);
      expect(fake.fetchActiveTopicsCalls, 2);
    });

    test('vocabListProvider (family): mở lại → gọi lại với cùng topicId', () async {
      final fake = FakeVocabularyRepository(vocabularies: [makeVocabulary()]);
      final container = ProviderContainer(
        overrides: [vocabularyRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      final sub = container.listen(vocabListProvider('family'), (_, _) {});
      await container.read(vocabListProvider('family').future);
      expect(fake.fetchActiveByTopicCalls, 1);

      sub.close();
      await Future<void>.delayed(Duration.zero);

      await container.read(vocabListProvider('family').future);
      expect(fake.fetchActiveByTopicCalls, 2);
    });
  });
}
