import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../learning/domain/word_progress.dart';
import '../../../learning/presentation/providers/learning_providers.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../domain/weak_words.dart';

/// Kết quả tổng hợp danh sách từ yếu (L17). Theo mẫu [StatsOverview] của
/// stats_providers.dart: bắt MỌI lỗi đọc thành trạng thái error (có Thử lại)
/// thay vì ném — tránh Riverpod lên lịch retry timer khi provider lỗi.
class WeakWordsResult {
  const WeakWordsResult({required this.hasError, required this.items});

  final bool hasError;
  final List<WeakWordItem> items;

  static const empty = WeakWordsResult(hasError: false, items: []);

  static WeakWordsResult error() =>
      const WeakWordsResult(hasError: true, items: []);
}

/// Danh sách từ yếu: WordProgress có `isWeak == true` VÀ từ active VÀ chủ đề
/// active. Tiến độ mồ côi (từ đã bị ẩn/xóa hoặc chủ đề không còn active)
/// được bỏ qua — không crash.
///
/// - Auth qua `select` (giống homeOverviewProvider); loading → giữ loading;
///   uid null → rỗng.
/// - Chốt repository TRƯỚC mọi await; đọc MỘT lần fetchAll + fetchAllActive +
///   fetchActiveTopics.
final weakWordsProvider = FutureProvider.autoDispose<WeakWordsResult>((ref) async {
  final uid = ref.watch(authStateProvider.select((a) => a.value));
  final resolvedUid = uid ?? await _awaitFirstAuthValue(ref);
  if (resolvedUid == null) return WeakWordsResult.empty;

  try {
    final progressRepo = ref.read(progressRepositoryProvider);
    final vocabRepo = ref.read(vocabularyRepositoryProvider);
    final topicRepo = ref.read(topicRepositoryProvider);

    final results = await Future.wait<Object?>([
      progressRepo.fetchAll(uid: resolvedUid),
      vocabRepo.fetchAllActive(),
      topicRepo.fetchActiveTopics(),
    ]);
    final progress = results[0] as List<WordProgress>;
    final activeVocabs = results[1] as List<Vocabulary>;
    final activeTopics = results[2] as List<Topic>;

    final activeTopicIds = {for (final t in activeTopics) t.id};
    final vocabById = {for (final v in activeVocabs) v.id: v};

    final items = <WeakWordItem>[];
    for (final p in progress) {
      if (!p.isWeak) continue;
      final v = vocabById[p.wordId];
      if (v == null || !activeTopicIds.contains(v.topicId)) continue;
      items.add(WeakWordItem(vocabulary: v, progress: p));
    }
    return WeakWordsResult(hasError: false, items: items);
  } catch (_) {
    return WeakWordsResult.error();
  }
});

/// Chờ authStateProvider phát giá trị đầu tiên (trạng thái loading).
/// Trả về uid (có thể null nếu người dùng chưa đăng nhập).
Future<String?> _awaitFirstAuthValue(Ref ref) async {
  var auth = ref.read(authStateProvider);
  if (auth.hasValue) return auth.value;
  final completer = Completer<String?>();
  final subscription = ref.listen(authStateProvider, (previous, next) {
    if (next.hasValue && !completer.isCompleted) completer.complete(next.value);
  });
  // Kiểm tra lại sau khi đã subscribe (tránh mất event giữa read và listen).
  auth = ref.read(authStateProvider);
  if (auth.hasValue && !completer.isCompleted) completer.complete(auth.value);
  try {
    return await completer.future;
  } finally {
    subscription.close();
  }
}
