import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/learning_constants.dart';
import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../vocabulary/domain/offline_data_policy.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../../vocabulary/domain/vocabulary_repository.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../data/firestore_progress_repository.dart';
import '../../domain/progress_repository.dart';
import '../../domain/session_summary.dart';
import '../../domain/study_session_sink.dart';
import '../../domain/topic_mastery.dart';
import '../../domain/word_progress.dart';
import '../../domain/word_progress_mapper.dart';

/// Repository tiến độ (mặc định Firestore).
final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => FirestoreProgressRepository(firestore: ref.watch(firestoreProvider)),
);

/// Ổ cắm xuất SessionSummary — mặc định không làm gì (P8 sẽ thay).
final studySessionSinkProvider = Provider<StudySessionSink>(
  (_) => const NoopStudySessionSink(),
);

/// Tiến độ học (users/{uid}/word_progress) của một chủ đề — dùng cho màn
/// danh sách từ L13.
///
/// - Watch auth bằng `select`: chỉ rebuild khi UID đổi (cùng uid phát lại
///   không gây đọc lại / làm mất phiên).
/// - Khi auth đang loading → giữ trạng thái loading (không trả {} sớm rồi
///   "đóng băng" như chưa có tiến độ).
/// - uid null sau khi đã có giá trị (chưa đăng nhập) → {} (rỗng hợp lệ).
/// - KHÔNG dùng ensureAvailable: tiến độ rỗng là hợp lệ.
final progressByTopicProvider =
    FutureProvider.autoDispose.family<Map<String, WordProgress>, String>(
  (ref, topicId) async {
    final uid = ref.watch(authStateProvider.select((a) => a.value));
    final resolvedUid = uid ?? await _awaitFirstAuthValue(ref);
    if (resolvedUid == null) return const <String, WordProgress>{};
    return ref.watch(progressRepositoryProvider).fetchByTopic(
          uid: resolvedUid,
          topicId: topicId,
        );
  },
);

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

/// Mức độ hoàn thành (%) theo chủ đề cho lưới L03 (/topics): map topicId →
/// số từ Thuần thục. Đọc toàn bộ word_progress + toàn bộ từ active.
///
/// - Auth qua `select` như [progressByTopicProvider]; auth loading → giữ
///   loading; uid null → map rỗng.
/// - Chốt repository TRƯỚC mọi await (kể cả `_awaitFirstAuthValue`) để tránh
///   rebuild/đọc lại khi dependency đổi.
final topicMasteryProvider = FutureProvider.autoDispose<Map<String, int>>(
  (ref) async {
    final progressRepo = ref.watch(progressRepositoryProvider);
    final vocabRepo = ref.watch(vocabularyRepositoryProvider);

    final uid = ref.watch(authStateProvider.select((a) => a.value));
    final resolvedUid = uid ?? await _awaitFirstAuthValue(ref);
    if (resolvedUid == null) return const <String, int>{};

    final results = await Future.wait<Object>([
      progressRepo.fetchAll(uid: resolvedUid),
      vocabRepo.fetchAllActive(),
    ]);
    return TopicMastery.countMasteredByTopic(
      progress: results[0] as List<WordProgress>,
      activeVocabularies: results[1] as List<Vocabulary>,
    );
  },
);

/// Controller phiên học L04 theo chủ đề.
final learningControllerProvider =
    AsyncNotifierProvider.autoDispose.family<LearningController, LearningState, String>(
  (topicId) => LearningController(topicId),
);

/// Phiên học MỘT từ (route /learn/:topicId/word/:wordId) — dùng chung
/// [LearningController] với `onlyWordId`. Khóa bằng record để tách biệt với
/// phiên học cả chủ đề (không đổi kiểu khóa của [learningControllerProvider]).
final learningWordControllerProvider = AsyncNotifierProvider.autoDispose.family<
    LearningController,
    LearningState,
    ({String topicId, String wordId})>(
  (arg) => LearningController(arg.topicId, onlyWordId: arg.wordId),
);

/// Trạng thái màn hình học (L04).
sealed class LearningState {
  const LearningState();
}

class LearningLoading extends LearningState {
  const LearningLoading();
}

class LearningError extends LearningState {
  const LearningError(this.error);

  final Object error;
}

/// Không còn từ mới trong chủ đề.
class LearningEmpty extends LearningState {
  const LearningEmpty();
}

class LearningActive extends LearningState {
  const LearningActive({
    required this.queue,
    required this.index,
    required this.isFlipped,
    required this.rated,
    required this.startedAt,
  });

  final List<Vocabulary> queue;
  final int index;
  final bool isFlipped;

  /// Các wordId đã chấm (mỗi từ chỉ chấm một lần).
  final Set<String> rated;
  final DateTime startedAt;

  Vocabulary get current => queue[index];
  int get total => queue.length;
  int get studiedCount => rated.length;

  /// Tiến độ hiển thị (khớp wireframe: k/N).
  double get progress => total == 0 ? 0 : (index + 1) / total;
}

class LearningCompleted extends LearningState {
  const LearningCompleted(this.summary);

  final SessionSummary summary;
}

class LearningController extends AsyncNotifier<LearningState> {
  LearningController(this._topicId, {this.onlyWordId});

  final String _topicId;

  /// Khi khác null: phiên chỉ học ĐÚNG từ này (học riêng từ màn chi tiết từ).
  /// Chỉ hoạt động nếu từ còn active và CHƯA có tiến độ; ngược lại → LearningEmpty.
  final String? onlyWordId;

  String? _uid;
  VocabularyRepository? _vocabularyRepository;
  ProgressRepository? _progressRepository;
  StudySessionSink? _sink;
  DateTime Function() _now = DateTime.now;

  int _correctCount = 0;
  int _incorrectCount = 0;
  final Map<int, int> _ratingCounts = {};
  bool _finished = false;

  /// Tập id từ ACTIVE của chủ đề (chụp khi dựng phiên) — để tính topicCompleted.
  late Set<String> _activeIds;

  /// Tập id từ đã có tiến độ TRƯỚC phiên (key của progressByWord).
  late Set<String> _progressedBeforeIds;

  /// Cờ hoàn thành chủ đề: hợp của (id từ đã có tiến độ trước phiên) và
  /// (id từ đã đánh giá trong phiên) phủ hết tập id từ active của chủ đề.
  ///
  /// Tiến độ mồ côi (từ đã bị ẩn/xóa) không nằm trong [activeIds] nên
  /// không được tính vào việc phủ. Trả false khi [activeIds] rỗng (không
  /// có từ active → không thể hoàn thành chủ đề).
  static bool isTopicCompleted({
    required Set<String> activeIds,
    required Set<String> progressedBeforeIds,
    required Set<String> ratedIds,
  }) {
    if (activeIds.isEmpty) return false;
    for (final id in activeIds) {
      if (!progressedBeforeIds.contains(id) && !ratedIds.contains(id)) {
        return false;
      }
    }
    return true;
  }

  @override
  Future<LearningState> build() async {
    final auth = ref.watch(authStateProvider);
    final uid = auth.value;
    if (uid == null) {
      // Chưa có value: đang loading → đợi stream auth phát (rebuild) hoặc
      // đã xác định chưa đăng nhập (auth.hasValue=true nhưng value=null).
      return auth.hasValue
          ? LearningError(StateError('Chưa đăng nhập.'))
          : const LearningLoading();
    }

    // Chốt các dependency ngay khi dựng (dùng lại cho các thao tác sau —
    // không đọc lại ref/FirebaseAuth; handler lỗi KHÔNG dùng ref/state).
    _uid = uid;
    _vocabularyRepository = ref.watch(vocabularyRepositoryProvider);
    _progressRepository = ref.watch(progressRepositoryProvider);
    _sink = ref.watch(studySessionSinkProvider);
    _now = ref.read(nowProvider);

    _correctCount = 0;
    _incorrectCount = 0;
    _ratingCounts.clear();
    _finished = false;

    try {
      final results = await Future.wait<Object>([
        _vocabularyRepository!.fetchActiveByTopic(_topicId),
        _progressRepository!.fetchByTopic(uid: uid, topicId: _topicId),
      ]);
      final vocabularies = results[0] as List<Vocabulary>;
      final progressByWord = results[1] as Map<String, WordProgress>;

      _activeIds = {for (final v in vocabularies) v.id};
      _progressedBeforeIds = progressByWord.keys.toSet();

      // Hàng đợi: chế độ một từ → chỉ [từ đích] nếu còn active và CHƯA có
      // tiến độ; ngược lại → LearningEmpty. Chế độ chủ đề → từ active chưa
      // có tiến độ, tối đa newWordsPerSession, giữ thứ tự ổn định.
      final queue = <Vocabulary>[];
      if (onlyWordId != null) {
        Vocabulary? target;
        for (final v in vocabularies) {
          if (v.id == onlyWordId) {
            target = v;
            break;
          }
        }
        if (target == null || progressByWord.containsKey(target.id)) {
          return const LearningEmpty();
        }
        queue.add(target);
      } else {
        for (final v in vocabularies) {
          if (!progressByWord.containsKey(v.id)) {
            queue.add(v);
          }
          if (queue.length >= LearningConstants.newWordsPerSession) break;
        }
      }
      if (queue.isEmpty) return const LearningEmpty();
      return LearningActive(
        queue: queue,
        index: 0,
        isFlipped: false,
        rated: <String>{},
        startedAt: _now().toUtc(),
      );
    } on OfflineDataUnavailableException catch (e) {
      return LearningError(e);
    } on Exception catch (e) {
      return LearningError(e);
    }
  }

  void flipCard() {
    if (_finished) return;
    final s = state.value;
    if (s is! LearningActive) return;
    if (s.rated.contains(s.current.id)) return;
    state = AsyncData(LearningActive(
      queue: s.queue,
      index: s.index,
      isFlipped: !s.isFlipped,
      rated: s.rated,
      startedAt: s.startedAt,
    ));
  }

  /// Chấm [rating] 1–4 cho thẻ hiện tại. Chỉ chấp nhận khi thẻ đang ở mặt
  /// sau và chưa chấm (chống nhấn đúp). “Học lại” KHÔNG xếp lại thẻ.
  void rate(int rating) {
    if (_finished) return;
    final s = state.value;
    if (s is! LearningActive) return;
    if (!s.isFlipped) return;
    if (s.rated.contains(s.current.id)) return;

    final vocab = s.current;
    final progress = WordProgressMapper.applyReview(
      null,
      wordId: vocab.id,
      topicId: _topicId,
      rating: rating,
      now: _now(),
    );

    // Lưu tiến độ: unawaited + bắt lỗi. Handler KHÔNG dùng ref/state (controller
    // autoDispose có thể đã bị hủy) — chỉ debugPrint.
    final repo = _progressRepository;
    final uid = _uid;
    if (repo != null && uid != null) {
      unawaited(
        repo.save(uid: uid, progress: progress).catchError((
          Object e,
          StackTrace st,
        ) {
          if (kDebugMode) {
            debugPrint('Lưu tiến độ thất bại (word=${vocab.id}): $e');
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

    final newRated = {...s.rated, vocab.id};
    if (s.index + 1 >= s.total) {
      _finish(newRated.length, s.startedAt, newRated);
    } else {
      state = AsyncData(LearningActive(
        queue: s.queue,
        index: s.index + 1,
        isFlipped: false,
        rated: newRated,
        startedAt: s.startedAt,
      ));
    }
  }

  /// Thoát giữa chừng: nếu đã học ≥ 1 từ thì đẩy SessionSummary vào sink
  /// (một lần duy nhất mỗi phiên).
  void exitEarly() {
    if (_finished) return;
    final s = state.value;
    if (s is! LearningActive) return;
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
      topicId: _topicId,
      topicCompleted: isTopicCompleted(
        activeIds: _activeIds,
        progressedBeforeIds: _progressedBeforeIds,
        ratedIds: s.rated,
      ),
    ));
  }

  void _finish(int wordsStudied, DateTime startedAt, Set<String> rated) {
    _finished = true;
    final summary = SessionSummary(
      startedAt: startedAt,
      finishedAt: _now().toUtc(),
      wordsStudied: wordsStudied,
      correctCount: _correctCount,
      incorrectCount: _incorrectCount,
      ratingCounts: _ratingCounts,
      topicId: _topicId,
      topicCompleted: isTopicCompleted(
        activeIds: _activeIds,
        progressedBeforeIds: _progressedBeforeIds,
        ratedIds: rated,
      ),
    );
    state = AsyncData(LearningCompleted(summary));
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
