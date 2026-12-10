import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';
import 'package:vocaboost_app/features/statistics/presentation/providers/weak_words_providers.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';

final defaultWeakNow = DateTime.utc(2026, 11, 20, 8, 0);

WordProgress _weakProgress(String wordId, {String topicId = 'family'}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 3,
      difficulty: 8.5,
      nextReviewDate: DateTime.utc(2026, 12, 1),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: 4,
      correctReviews: 1,
      state: 'review',
      lastRating: 1,
      pronunciationBestScore: 0,
      isWeak: true,
    );

WordProgress _notWeakProgress(String wordId) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 12, 1),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: 4,
      correctReviews: 4,
      state: 'review',
      lastRating: 4,
      pronunciationBestScore: 0,
      isWeak: false,
    );

ProviderContainer makeWeakContainer({
  FakeProgressRepository? progress,
  FakeVocabularyRepository? vocab,
  FakeTopicRepository? topics,
}) {
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith((ref) => Stream.value('u1')),
      progressRepositoryProvider.overrideWithValue(progress ?? FakeProgressRepository()),
      vocabularyRepositoryProvider.overrideWithValue(vocab ?? FakeVocabularyRepository()),
      topicRepositoryProvider.overrideWithValue(topics ?? FakeTopicRepository()),
      nowProvider.overrideWithValue(() => defaultWeakNow),
    ],
  );
  addTearDown(container.dispose);
  // Giữ listener để autoDispose provider không bị dispose giữa chừng khi chỉ
  // dùng read(.future).
  final listener = container.listen(weakWordsProvider, (_, _) {});
  addTearDown(listener.close);
  return container;
}

void main() {
  group('weakWordsProvider', () {
    test('chỉ giữ isWeak == true; từ không yếu bị loại', () async {
      final progress = FakeProgressRepository(progressByWord: {
        'w1': _weakProgress('w1'),
        'w2': _notWeakProgress('w2'),
      });
      final vocab = FakeVocabularyRepository(vocabularies: [
        makeVocabulary(id: 'w1', topicId: 'family'),
        makeVocabulary(id: 'w2', topicId: 'family'),
      ]);
      final topics = FakeTopicRepository(topics: [makeTopic(id: 'family')]);
      final container = makeWeakContainer(progress: progress, vocab: vocab, topics: topics);

      final result = await container.read(weakWordsProvider.future);
      expect(result.hasError, isFalse);
      expect(result.items.map((e) => e.vocabulary.id), ['w1']);
    });

    test('bỏ qua từ bị ẩn nhưng chủ đề còn active', () async {
      final progress = FakeProgressRepository(progressByWord: {
        'w1': _weakProgress('w1'),
      });
      final vocab = FakeVocabularyRepository(vocabularies: [
        makeVocabulary(id: 'w1', topicId: 'family', isActive: false),
      ]);
      final topics = FakeTopicRepository(topics: [makeTopic(id: 'family')]);
      final container = makeWeakContainer(progress: progress, vocab: vocab, topics: topics);

      final result = await container.read(weakWordsProvider.future);
      expect(result.items, isEmpty);
    });

    test('bỏ qua chủ đề bị ẩn (không nằm trong danh sách active)', () async {
      final progress = FakeProgressRepository(progressByWord: {
        'w1': _weakProgress('w1'),
      });
      final vocab = FakeVocabularyRepository(vocabularies: [
        makeVocabulary(id: 'w1', topicId: 'family'),
      ]);
      // Firestore's fetchActiveTopics luôn lọc isActive == true nên chủ đề ẩn
      // không xuất hiện trong danh sách active → progress của nó phải được bỏ qua.
      final topics = FakeTopicRepository(topics: []);
      final container = makeWeakContainer(progress: progress, vocab: vocab, topics: topics);

      final result = await container.read(weakWordsProvider.future);
      expect(result.items, isEmpty);
    });

    test('bỏ qua tiến độ mồ côi (từ không tồn tại) — không crash', () async {
      final progress = FakeProgressRepository(progressByWord: {
        'orphan': _weakProgress('orphan'),
        'w1': _weakProgress('w1'),
      });
      final vocab = FakeVocabularyRepository(vocabularies: [
        makeVocabulary(id: 'w1', topicId: 'family'),
      ]);
      final topics = FakeTopicRepository(topics: [makeTopic(id: 'family')]);
      final container = makeWeakContainer(progress: progress, vocab: vocab, topics: topics);

      final result = await container.read(weakWordsProvider.future);
      expect(result.items.map((e) => e.vocabulary.id), ['w1']);
    });

    test('rỗng: không có từ yếu → items rỗng, hasError false', () async {
      final container = makeWeakContainer();
      final result = await container.read(weakWordsProvider.future);
      expect(result.hasError, isFalse);
      expect(result.items, isEmpty);
    });

    test('lỗi đọc → hasError true', () async {
      final progress = FakeProgressRepository(errorToThrow: Exception('boom'));
      final container = makeWeakContainer(progress: progress);
      final result = await container.read(weakWordsProvider.future);
      expect(result.hasError, isTrue);
    });
  });
}
