import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../statistics/domain/study_target_progress.dart';
import '../../../statistics/domain/topic_suggestion.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../../vocabulary/domain/visible_vocabularies.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../domain/topic_mastery.dart';
import '../../domain/word_progress.dart';
import 'learning_providers.dart';

/// Dữ liệu tổng hợp cho màn Home (P8-3): số từ đến hạn + gợi ý chủ đề.
/// Tất cả đều tính từ MỘT lần đọc fetchAll tiến độ (không đọc N lần theo chủ đề).
class HomeOverview {
  const HomeOverview({
    required this.dueCount,
    required this.suggestions,
    required this.masteredByTopic,
    required this.activeTopics,
    this.hasError = false,
    this.targetWords = 0,
    this.learnedWords = 0,
  });

  /// Số từ đến hạn (nextReviewDate <= now) thuộc chủ đề active và từ active —
  /// cùng điều kiện lọc với hàng đợi /review, nhưng KHÔNG cắt theo giới hạn phiên.
  final int dueCount;

  final List<TopicSuggestion> suggestions;

  /// Số từ Thuần thục theo chủ đề (cùng số liệu lưới /topics).
  final Map<String, int> masteredByTopic;

  /// Danh sách chủ đề active (để render thẻ gợi ý).
  final List<Topic> activeTopics;

  /// true khi một trong các phép đọc thất bại (UI hiển thị inline error + retry).
  final bool hasError;

  /// Số từ active thuộc chủ đề active (mục tiêu dự báo) — cùng định nghĩa
  /// với màn Thống kê (P10-3b), tính qua `computeStudyTargetProgress`.
  final int targetWords;

  /// Số WordProgress thuộc đúng tập từ đó (luôn ≤ targetWords).
  final int learnedWords;

  static const empty = HomeOverview(
    dueCount: 0,
    suggestions: [],
    masteredByTopic: {},
    activeTopics: [],
  );

  static HomeOverview error() => const HomeOverview(
        dueCount: 0,
        suggestions: [],
        masteredByTopic: {},
        activeTopics: [],
        hasError: true,
      );
}

/// Tổng hợp dữ liệu Home.
///
/// - Auth qua `select` (giống topicMasteryProvider); loading → giữ loading;
///   uid null → HomeOverview rỗng.
/// - Chốt repository TRƯỚC mọi await (kể cả `_awaitFirstAuthValue`).
/// - Bắt MỌI lỗi đọc: trả HomeOverview.error() thay vì ném — tránh Riverpod
///   lên lịch retry timer khi provider lỗi (vd. test thiếu Firestore) và giúp
///   Home luôn hiện khu "Luyện tập" + inline error có nút Thử lại.
final homeOverviewProvider = FutureProvider.autoDispose<HomeOverview>((ref) async {
  final uid = ref.watch(authStateProvider.select((a) => a.value));
  final resolvedUid = uid ?? await _awaitFirstAuthValue(ref);
  if (resolvedUid == null) return HomeOverview.empty;

  try {
    // Dùng `ref.read` thay `ref.watch`: nếu repository lỗi (vd. thiếu Firestore
    // trong test), lỗi ném đồng bộ và bị bắt ở đây → trả HomeOverview.error()
    // thay vì để Riverpod lên lịch triggerRetry timer.
    final progressRepo = ref.read(progressRepositoryProvider);
    final vocabRepo = ref.read(vocabularyRepositoryProvider);
    final topicRepo = ref.read(topicRepositoryProvider);

    final results = await Future.wait<Object>([
      progressRepo.fetchAll(uid: resolvedUid),
      vocabRepo.fetchAllActive(),
      topicRepo.fetchActiveTopics(),
    ]);
    final progress = results[0] as List<WordProgress>;
    final activeVocabs = results[1] as List<Vocabulary>;
    final activeTopics = results[2] as List<Topic>;

    final activeTopicIds = {for (final t in activeTopics) t.id};
    final visible = visibleVocabularies(
      activeVocabs: activeVocabs,
      activeTopicIds: activeTopicIds,
    );
    final activeWordIds = {for (final v in visible) v.id};
    final now = ref.read(nowProvider)().toUtc();

    var dueCount = 0;
    for (final p in progress) {
      if (p.nextReviewDate.isAfter(now)) continue;
      if (!activeTopicIds.contains(p.topicId)) continue;
      if (!activeWordIds.contains(p.wordId)) continue;
      dueCount++;
    }

    final target = computeStudyTargetProgress(
      progress: progress,
      activeVocabs: activeVocabs,
      activeTopics: activeTopics,
    );

    return HomeOverview(
      dueCount: dueCount,
      suggestions: TopicSuggestionEngine.suggest(
        progress: progress,
        activeTopicIds: activeTopicIds,
        now: now,
      ),
      masteredByTopic: TopicMastery.countMasteredByTopic(
        progress: progress,
        activeVocabularies: activeVocabs,
      ),
      activeTopics: activeTopics,
      targetWords: target.targetWords,
      learnedWords: target.learnedWords,
    );
  } catch (_) {
    return HomeOverview.error();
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
