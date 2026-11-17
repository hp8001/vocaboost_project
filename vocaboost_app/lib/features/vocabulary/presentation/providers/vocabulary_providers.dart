import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/flutter_tts_service.dart';
import '../../../../core/services/tts_service.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/firestore_topic_repository.dart';
import '../../data/firestore_vocabulary_repository.dart';
import '../../domain/topic.dart';
import '../../domain/topic_repository.dart';
import '../../domain/vocabulary.dart';
import '../../domain/vocabulary_repository.dart';

// ── Dependencies ──────────────────────────────────────────────

final topicRepositoryProvider = Provider<TopicRepository>(
  (ref) => FirestoreTopicRepository(firestore: ref.watch(firestoreProvider)),
);

final vocabularyRepositoryProvider = Provider<VocabularyRepository>(
  (ref) =>
      FirestoreVocabularyRepository(firestore: ref.watch(firestoreProvider)),
);

final ttsServiceProvider = Provider<TtsService>((_) => FlutterTtsService());

// ── Dữ liệu ───────────────────────────────────────────────────

/// Danh sách chủ đề đang hoạt động (đã sắp theo `order`).
final topicListProvider = FutureProvider<List<Topic>>(
  (ref) => ref.watch(topicRepositoryProvider).fetchActiveTopics(),
);

/// Một chủ đề theo id (dùng cho tiêu đề các màn con).
final topicByIdProvider = FutureProvider.family<Topic?, String>(
  (ref, id) => ref.watch(topicRepositoryProvider).fetchTopicById(id),
);

/// Danh sách từ hoạt động của một chủ đề.
final vocabListProvider = FutureProvider.family<List<Vocabulary>, String>(
  (ref, topicId) =>
      ref.watch(vocabularyRepositoryProvider).fetchActiveByTopic(topicId),
);

/// Một từ theo id (fallback khi vào thẳng VocabDetail qua deep-link).
final vocabularyByIdProvider = FutureProvider.family<Vocabulary?, String>(
  (ref, id) => ref.watch(vocabularyRepositoryProvider).fetchVocabularyById(id),
);
