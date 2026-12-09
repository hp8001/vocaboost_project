import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/statistics_constants.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../../learning/domain/word_progress.dart';
import '../../../learning/presentation/providers/learning_providers.dart';
import '../../data/firestore_study_session_reader.dart';
import '../../domain/average_pronunciation.dart';
import '../../domain/study_forecast.dart';
import '../../domain/study_session.dart';
import '../../domain/study_session_reader.dart';
import '../../domain/topic_accuracy.dart';
import '../../domain/words_per_day.dart';

/// Repository phiên học (mặc định Firestore) — dùng cho màn Thống kê.
final studySessionReaderProvider = Provider<StudySessionReader>(
  (ref) => FirestoreStudySessionReader(firestore: ref.watch(firestoreProvider)),
);

/// Dữ liệu tổng hợp cho màn Thống kê (L07). Tất cả được tính từ MỘT lần
/// đọc sessions 30 ngày + progress + vocab/topic active (không đọc lại khi
/// đổi cửa sổ 7/30 ngày ở UI).
class StatsOverview {
  const StatsOverview({
    required this.hasError,
    required this.isEmpty,
    required this.targetWords,
    required this.learned,
    required this.firstStudyDate,
    required this.dayCounts7,
    required this.dayCounts30,
    required this.topicAccuracy,
    required this.pronunciation,
    required this.forecast,
    required this.activeTopics,
  });

  final bool hasError;

  /// true khi chưa có PHIÊN NÀO (firstSessionDate == null) VÀ chưa có tiến độ
  /// (KHÔNG dựa vào danh sách phiên 30 ngày).
  final bool isEmpty;

  /// Số từ active thuộc chủ đề active (mục tiêu dự báo).
  final int targetWords;

  /// Số WordProgress có wordId thuộc đúng tập từ đó (luôn ≤ targetWords).
  final int learned;

  final DateTime? firstStudyDate;

  final List<DayWordCount> dayCounts7;
  final List<DayWordCount> dayCounts30;

  /// Sắp xếp TĂNG DẦN theo correctRate (chủ đề yếu lên đầu).
  final List<TopicAccuracy> topicAccuracy;

  final AveragePronunciationResult pronunciation;
  final StudyForecast forecast;
  final List<Topic> activeTopics;

  static const empty = StatsOverview(
    hasError: false,
    isEmpty: true,
    targetWords: 0,
    learned: 0,
    firstStudyDate: null,
    dayCounts7: [],
    dayCounts30: [],
    topicAccuracy: [],
    pronunciation: AveragePronunciationResult(
      averageBestScore: null,
      practicedWordsCount: 0,
    ),
    forecast: NotEnoughData(),
    activeTopics: [],
  );

  static StatsOverview error() => const StatsOverview(
        hasError: true,
        isEmpty: false,
        targetWords: 0,
        learned: 0,
        firstStudyDate: null,
        dayCounts7: [],
        dayCounts30: [],
        topicAccuracy: [],
        pronunciation: AveragePronunciationResult(
          averageBestScore: null,
          practicedWordsCount: 0,
        ),
        forecast: NotEnoughData(),
        activeTopics: [],
      );
}

/// Tổng hợp dữ liệu Thống kê (P10-2).
///
/// - Auth qua `select` (giống homeOverviewProvider); loading → giữ loading;
///   uid null → StatsOverview rỗng.
/// - Chốt repository TRƯỚC mọi await. Bắt MỌI lỗi đọc: trả StatsOverview.error()
///   thay vì ném — tránh Riverpod lên lịch retry timer khi provider lỗi.
final statsOverviewProvider = FutureProvider.autoDispose<StatsOverview>((ref) async {
  final uid = ref.watch(authStateProvider.select((a) => a.value));
  final resolvedUid = uid ?? await _awaitFirstAuthValue(ref);
  if (resolvedUid == null) return StatsOverview.empty;

  try {
    final sessionReader = ref.read(studySessionReaderProvider);
    final progressRepo = ref.read(progressRepositoryProvider);
    final vocabRepo = ref.read(vocabularyRepositoryProvider);
    final topicRepo = ref.read(topicRepositoryProvider);

    final now = ref.read(nowProvider)().toUtc();
    final since = startOfVietnamDayUtc(now)
        .subtract(Duration(days: StatisticsConstants.wordsPerDayWindow30Days - 1));

    final results = await Future.wait<Object?>([
      sessionReader.fetchSince(uid: resolvedUid, since: since),
      sessionReader.fetchFirstSessionDate(uid: resolvedUid),
      progressRepo.fetchAll(uid: resolvedUid),
      vocabRepo.fetchAllActive(),
      topicRepo.fetchActiveTopics(),
    ]);
    final sessions = results[0] as List<StudySession>;
    final firstStudyDate = results[1] as DateTime?;
    final progress = results[2] as List<WordProgress>;
    final activeVocabs = results[3] as List<Vocabulary>;
    final activeTopics = results[4] as List<Topic>;

    final activeTopicIds = {for (final t in activeTopics) t.id};
    final activeWords =
        activeVocabs.where((v) => activeTopicIds.contains(v.topicId)).toList();
    final activeWordIds = {for (final v in activeWords) v.id};
    final targetWords = activeWords.length;
    final learned = progress.where((p) => activeWordIds.contains(p.wordId)).length;

    final topicAccuracy = TopicAccuracyEngine.accuracyByTopic(
      progress: progress,
      activeTopicIds: activeTopicIds,
    )..sort((a, b) => a.correctRate.compareTo(b.correctRate));

    return StatsOverview(
      hasError: false,
      isEmpty: firstStudyDate == null && progress.isEmpty,
      targetWords: targetWords,
      learned: learned,
      firstStudyDate: firstStudyDate,
      dayCounts7: WordsPerDay.perDay(
        sessions: sessions,
        now: now,
        days: StatisticsConstants.wordsPerDayWindow7Days,
      ),
      dayCounts30: WordsPerDay.perDay(
        sessions: sessions,
        now: now,
        days: StatisticsConstants.wordsPerDayWindow30Days,
      ),
      topicAccuracy: topicAccuracy,
      pronunciation: AveragePronunciation.average(progress: progress),
      forecast: StudyForecastEngine.forecast(
        targetWords: targetWords,
        learned: learned,
        firstStudyDate: firstStudyDate,
        now: now,
      ),
      activeTopics: activeTopics,
    );
  } catch (_) {
    return StatsOverview.error();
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

