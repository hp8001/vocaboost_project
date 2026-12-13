import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/learning_constants.dart';
import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../../vocabulary/domain/topic_repository.dart';
import '../../../vocabulary/domain/visible_vocabularies.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../../vocabulary/domain/vocabulary_repository.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../domain/progress_repository.dart';
import '../../domain/session_summary.dart';
import '../../domain/study_session_sink.dart';
import '../../domain/word_progress.dart';
import '../../domain/word_progress_mapper.dart';
import 'learning_providers.dart';

/// Một từ trong hàng đợi ôn tập: từ active + tiến độ hiện có (đến hạn).
class ReviewCard {
  const ReviewCard({required this.vocab, required this.progress});

  final Vocabulary vocab;
  final WordProgress progress;
}

final reviewControllerProvider =
    AsyncNotifierProvider.autoDispose<ReviewController, ReviewState>(
  () => ReviewController(),
);

sealed class ReviewState {
  const ReviewState();
}

class ReviewLoading extends ReviewState {
  const ReviewLoading();
}

class ReviewError extends ReviewState {
  const ReviewError(this.error);

  final Object error;
}

class ReviewEmpty extends ReviewState {
  const ReviewEmpty();
}

class ReviewActive extends ReviewState {
  const ReviewActive({
    required this.queue,
    required this.index,
    required this.isFlipped,
    required this.rated,
    required this.startedAt,
    this.ratedProgress,
  });

  final List<ReviewCard> queue;
  final int index;
  final bool isFlipped;
  final Set<String> rated;
  final DateTime startedAt;

  /// WordProgress mới nhất sau khi chấm thẻ hiện tại (null nếu chưa chấm).
  final WordProgress? ratedProgress;

  int get total => queue.length;
  ReviewCard get current => queue[index];
}

class ReviewCompleted extends ReviewState {
  const ReviewCompleted(this.summary);

  final SessionSummary summary;
}
class ReviewController extends AsyncNotifier<ReviewState> {
  String? _uid;
  ProgressRepository? _progressRepository;
  VocabularyRepository? _vocabularyRepository;
  TopicRepository? _topicRepository;
  StudySessionSink? _sink;
  DateTime Function() _now = DateTime.now;

  int _correctCount = 0;
  int _incorrectCount = 0;
  final Map<int, int> _ratingCounts = {};
  bool _finished = false;

  @override
  Future<ReviewState> build() async {
    final auth = ref.watch(authStateProvider);
    final uid = auth.value;
    if (uid == null) {
      return auth.hasValue
          ? ReviewError(StateError('Chưa đăng nhập.'))
          : const ReviewLoading();
    }

    _uid = uid;
    _progressRepository = ref.watch(progressRepositoryProvider);
    _vocabularyRepository = ref.watch(vocabularyRepositoryProvider);
    _topicRepository = ref.watch(topicRepositoryProvider);
    _sink = ref.watch(studySessionSinkProvider);
    _now = ref.read(nowProvider);

    _correctCount = 0;
    _incorrectCount = 0;
    _ratingCounts.clear();
    _finished = false;

    try {
      // fetchDue trước; rỗng → ReviewEmpty, KHÔNG gọi fetchAllActive.
      final due = await _progressRepository!.fetchDue(uid: uid, now: _now());
      if (due.isEmpty) return const ReviewEmpty();

      final results = await Future.wait<Object>([
        _vocabularyRepository!.fetchAllActive(),
        _topicRepository!.fetchActiveTopics(),
      ]);
      final active = results[0] as List<Vocabulary>;
      final topics = results[1] as List<Topic>;

      final activeTopicIds = {for (final t in topics) t.id};
      final visible = visibleVocabularies(
        activeVocabs: active,
        activeTopicIds: activeTopicIds,
      );
      final activeById = {for (final v in visible) v.id: v};

      final queue = <ReviewCard>[];
      for (final p in due) {
        final v = activeById[p.wordId];
        if (v == null) continue; // Bỏ qua bản ghi mồ côi (từ ẩn/xóa).
        queue.add(ReviewCard(vocab: v, progress: p));
        if (queue.length >= LearningConstants.reviewSessionLimit) break;
      }
      if (queue.isEmpty) return const ReviewEmpty();

      return ReviewActive(
        queue: queue,
        index: 0,
        isFlipped: false,
        rated: <String>{},
        startedAt: _now().toUtc(),
      );
    } on Exception catch (e) {
      return ReviewError(e);
    }
  }
  void flipCard() {
    if (_finished) return;
    final s = state.value;
    if (s is! ReviewActive) return;
    if (s.rated.contains(s.current.vocab.id)) return;
    state = AsyncData(ReviewActive(
      queue: s.queue,
      index: s.index,
      isFlipped: !s.isFlipped,
      rated: s.rated,
      startedAt: s.startedAt,
      ratedProgress: s.ratedProgress,
    ));
  }

  /// Chấm [rating] 1–4 cho thẻ hiện tại. Chỉ chấp nhận ở mặt sau và chưa
  /// chấm (chống nhấn đúp). Học lại KHÔNG xếp lại thẻ.
  void rate(int rating) {
    if (_finished) return;
    final s = state.value;
    if (s is! ReviewActive) return;
    if (!s.isFlipped) return;
    if (s.rated.contains(s.current.vocab.id)) return;

    final card = s.current;
    final progress = WordProgressMapper.applyReview(
      card.progress,
      wordId: card.vocab.id,
      topicId: card.vocab.topicId,
      rating: rating,
      now: _now(),
    );

    final repo = _progressRepository;
    final uid = _uid;
    if (repo != null && uid != null) {
      unawaited(
        repo.save(uid: uid, progress: progress).catchError((
          Object e,
          StackTrace st,
        ) {
          if (kDebugMode) {
            debugPrint('Lưu tiến độ ôn tập thất bại (word=${card.vocab.id}): $e');
          }
        }),
      );
    }

    if (SessionSummary.isCorrect(rating)) {
      _correctCount++;
    } else {
      _incorrectCount++;
    }
    _ratingCounts[rating] = (_ratingCounts[rating] ?? 0) + 1;

    final newRated = {...s.rated, card.vocab.id};
    state = AsyncData(ReviewActive(
      queue: s.queue,
      index: s.index,
      isFlipped: s.isFlipped,
      rated: newRated,
      startedAt: s.startedAt,
      ratedProgress: progress,
    ));
  }
  /// Tiếp tục sang thẻ kế tiếp (chỉ khi thẻ hiện tại đã được chấm).
  void continueNext() {
    if (_finished) return;
    final s = state.value;
    if (s is! ReviewActive) return;
    if (!s.rated.contains(s.current.vocab.id)) return;

    if (s.index + 1 >= s.total) {
      _finish(s.rated.length, s.startedAt);
      return;
    }
    state = AsyncData(ReviewActive(
      queue: s.queue,
      index: s.index + 1,
      isFlipped: false,
      rated: s.rated,
      startedAt: s.startedAt,
    ));
  }

  void exitEarly() {
    if (_finished) return;
    final s = state.value;
    if (s is! ReviewActive) return;
    final studied = s.rated.length;
    if (studied < 1) return;
    _finished = true;
    _acceptOnce(SessionSummary(
      startedAt: s.startedAt,
      finishedAt: _now().toUtc(),
      wordsStudied: studied,
      correctCount: _correctCount,
      incorrectCount: _incorrectCount,
      ratingCounts: _ratingCounts,
      sessionType: SessionType.review,
    ));
  }

  void _finish(int wordsStudied, DateTime startedAt) {
    _finished = true;
    final summary = SessionSummary(
      startedAt: startedAt,
      finishedAt: _now().toUtc(),
      wordsStudied: wordsStudied,
      correctCount: _correctCount,
      incorrectCount: _incorrectCount,
      ratingCounts: _ratingCounts,
      sessionType: SessionType.review,
    );
    state = AsyncData(ReviewCompleted(summary));
    _acceptOnce(summary);
  }

  void _acceptOnce(SessionSummary summary) {
    final sink = _sink;
    if (sink == null) return;
    unawaited(
      sink.accept(summary).catchError((Object e, StackTrace st) {
        if (kDebugMode) {
          debugPrint('Đẩy SessionSummary thất bại: $e');
        }
      }),
    );
  }
}
