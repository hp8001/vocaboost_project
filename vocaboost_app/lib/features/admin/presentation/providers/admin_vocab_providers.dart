import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/admin_constants.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../data/firestore_admin_vocab_repository.dart';
import '../../domain/admin_topic_repository.dart' show TopicNotFoundException;
import '../../domain/admin_vocab_repository.dart';
import 'admin_topic_providers.dart';

final adminVocabRepositoryProvider = Provider<AdminVocabRepository>(
  (ref) => FirestoreAdminVocabRepository(ref.watch(firestoreProvider)),
);

/// Trạng thái danh sách từ vựng quản trị (chủ đề đang lọc + danh sách từ).
class AdminVocabState {
  const AdminVocabState({required this.topicId, required this.words});

  final String? topicId;
  final List<Vocabulary> words;
}

/// Chủ đề đang được lọc trong màn Từ vựng.
final adminVocabSelectedTopicProvider =
    NotifierProvider.autoDispose<AdminVocabSelectedTopicNotifier, String?>(
  AdminVocabSelectedTopicNotifier.new,
);

class AdminVocabSelectedTopicNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String topicId) => state = topicId;
}

/// Danh sách từ của chủ đề đang lọc (kể cả ẩn), sắp theo `word` ở client.
final adminVocabProvider = AsyncNotifierProvider.autoDispose<
    AdminVocabNotifier, AdminVocabState>(AdminVocabNotifier.new);

/// Một từ theo id (form sửa).
final adminVocabByIdProvider = FutureProvider.autoDispose.family<Vocabulary?, String>(
  (ref, wordId) => ref.watch(adminVocabRepositoryProvider).fetchById(wordId),
);

/// Kết quả công tắc ẩn/hiện từ — tách biệt `topicNotFound` để màn có thể
/// hiển thị 'Chủ đề không tồn tại.' và invalidate danh sách.
enum AdminVocabToggleResult { success, error, timeout, topicNotFound }

class AdminVocabNotifier extends AsyncNotifier<AdminVocabState> {
  @override
  Future<AdminVocabState> build() async {
    // Mặc định: chọn chủ đề đầu tiên theo order nếu chưa có lựa chọn.
    final topics = await ref.watch(adminTopicsProvider.future);
    var topicId = ref.watch(adminVocabSelectedTopicProvider);
    if (topicId == null && topics.isNotEmpty) topicId = topics.first.id;
    if (topicId == null) {
      return const AdminVocabState(topicId: null, words: []);
    }
    final words = await ref.read(adminVocabRepositoryProvider).fetchByTopic(topicId);
    words.sort((a, b) => a.word.toLowerCase().compareTo(b.word.toLowerCase()));
    return AdminVocabState(topicId: topicId, words: words);
  }

  Future<void> selectTopic(String topicId) async {
    ref.read(adminVocabSelectedTopicProvider.notifier).select(topicId);
  }

  Future<AdminVocabToggleResult> setActive({
    required String wordId,
    required bool active,
  }) async {
    final current = state.value;
    if (current == null || current.topicId == null) {
      return AdminVocabToggleResult.error;
    }
    final index = current.words.indexWhere((w) => w.id == wordId);
    if (index < 0) return AdminVocabToggleResult.error;

    state = AsyncData(_withState(state: current, index: index, active: active));

    try {
      await ref
          .read(adminVocabRepositoryProvider)
          .setActive(wordId: wordId, active: active)
          .timeout(AdminConstants.writeTimeout);
      return AdminVocabToggleResult.success;
    } on TimeoutException {
      _revertElement(wordId, active);
      return AdminVocabToggleResult.timeout;
    } on TopicNotFoundException {
      // Chủ đề đã bị xóa: không revert (dòng sẽ biến mất sau invalidate).
      return AdminVocabToggleResult.topicNotFound;
    } catch (_) {
      _revertElement(wordId, active);
      return AdminVocabToggleResult.error;
    }
  }

  void _revertElement(String wordId, bool attemptedActive) {
    final latest = state.value;
    if (latest == null) return;
    final i = latest.words.indexWhere((w) => w.id == wordId);
    if (i < 0) return;
    state = AsyncData(
      _withState(state: latest, index: i, active: !attemptedActive),
    );
  }

  static AdminVocabState _withState({
    required AdminVocabState state,
    required int index,
    required bool active,
  }) {
    final next = [...state.words];
    next[index] = _withActive(next[index], active);
    return AdminVocabState(topicId: state.topicId, words: next);
  }

  static Vocabulary _withActive(Vocabulary v, bool active) => Vocabulary(
        id: v.id,
        word: v.word,
        meaning: v.meaning,
        ipa: v.ipa,
        exampleEn: v.exampleEn,
        exampleVi: v.exampleVi,
        topicId: v.topicId,
        partOfSpeech: v.partOfSpeech,
        cefrLevel: v.cefrLevel,
        isActive: active,
      );
}
