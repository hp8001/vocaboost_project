import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/quiz_constants.dart';
import '../../../../core/services/language_detection_service.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/normalize_text.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../../vocabulary/domain/topic_repository.dart';
import '../../../vocabulary/domain/visible_vocabularies.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../../vocabulary/domain/vocabulary_repository.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../domain/quiz_engine.dart';
import '../../domain/progress_repository.dart';
import '../../domain/session_summary.dart';
import '../../domain/study_session_sink.dart';
import '../../domain/word_progress.dart';
import '../../domain/word_progress_mapper.dart';
import 'learning_providers.dart';

/// Random inject được cho việc chọn nhiễu/xáo trộn đáp án — override trong test
/// để kết quả xác định.
final quizRandomProvider = Provider<math.Random>((_) => math.Random());

/// Kết quả gửi chuỗi [QuizController.submitText] (Điền từ L15).
enum SubmitTextResult {
  /// Chuỗi rỗng sau trim — bỏ qua, không làm gì.
  empty,
  /// Đang chờ nhận diện ngôn ngữ — chống gửi đúp.
  busy,
  /// Phiên không còn hợp lệ (đã kết thúc/hủy, câu đã có kết quả, hoặc sai
  /// chế độ) — không lưu, không gán state.
  ignored,
  /// Ngôn ngữ khác 'en' — không tính lượt, không đổi state phiên, cho nhập lại.
  notEnglish,
  /// Đã chấm xong (đúng/sai).
  accepted,
}

final quizControllerProvider =
    AsyncNotifierProvider.autoDispose.family<QuizController, QuizState, QuizMode>(
  (mode) => QuizController(mode),
);

/// Trạng thái màn bài kiểm tra (P7b).
sealed class QuizState {
  const QuizState();
}

class QuizLoading extends QuizState {
  const QuizLoading();
}

class QuizError extends QuizState {
  const QuizError(this.error);

  final Object error;
}

class QuizEmpty extends QuizState {
  const QuizEmpty();
}

/// Kết quả trả lời câu Trắc nghiệm hiện tại (null khi chưa trả lời).
class AnswerFeedback {
  const AnswerFeedback({required this.selectedOptionIndex, required this.isCorrect});

  final int selectedOptionIndex;
  final bool isCorrect;
}

/// Kết quả trả lời câu Điền từ hiện tại (null khi chưa trả lời).
class FillFeedback {
  const FillFeedback({required this.typedText, required this.isCorrect});

  final String typedText;
  final bool isCorrect;
}

class QuizActive extends QuizState {
  const QuizActive({
    required this.mode,
    required this.questions,
    required this.index,
    required this.startedAt,
    required this.rated,
    this.result,
    this.fillResult,
  });

  final QuizMode mode;
  final List<QuizQuestion> questions;
  final int index;
  final DateTime startedAt;

  /// Các wordId đã được trả lời (mỗi từ chỉ trả lời một lần/phiên).
  final Set<String> rated;

  /// Kết quả câu Trắc nghiệm hiện tại (null = chưa trả lời).
  final AnswerFeedback? result;

  /// Kết quả câu Điền từ hiện tại (null = chưa trả lời).
  final FillFeedback? fillResult;

  int get total => questions.length;
  QuizQuestion get current => questions[index];
}

class QuizCompleted extends QuizState {
  const QuizCompleted(this.summary);

  final SessionSummary summary;
}

class QuizController extends AsyncNotifier<QuizState> {
  QuizController(this.mode);

  final QuizMode mode;

  String? _uid;
  ProgressRepository? _progressRepository;
  VocabularyRepository? _vocabularyRepository;
  TopicRepository? _topicRepository;
  StudySessionSink? _sink;
  LanguageDetectionService? _languageDetection;
  DateTime Function() _now = DateTime.now;
  math.Random _random = math.Random();

  Map<String, WordProgress> _progressByWord = {};

  int _correctCount = 0;
  int _incorrectCount = 0;
  int _dueCorrectCount = 0;
  final Map<int, int> _ratingCounts = {};
  bool _finished = false;
  bool _anyProgressSaved = false;

  /// Có một yêu cầu [submitText] đang chờ nhận diện ngôn ngữ không.
  bool _textSubmitting = false;

  /// True khi controller đã bị hủy (provider disposed) — để [submitText] không
  /// truy cập ref/state sau await.
  bool _disposed = false;

  /// Có ít nhất một tiến độ được lưu trong phiên này không (để màn hình quyết
  /// định có invalidate topicMasteryProvider hay không).
  bool get anyProgressSaved => _anyProgressSaved;

  @override
  Future<QuizState> build() async {
    final auth = ref.watch(authStateProvider);
    final uid = auth.value;
    if (uid == null) {
      return auth.hasValue
          ? QuizError(StateError('Chưa đăng nhập.'))
          : const QuizLoading();
    }

    _uid = uid;
    _progressRepository = ref.watch(progressRepositoryProvider);
    _vocabularyRepository = ref.watch(vocabularyRepositoryProvider);
    _topicRepository = ref.watch(topicRepositoryProvider);
    _sink = ref.watch(studySessionSinkProvider);
    _now = ref.read(nowProvider);
    _random = ref.read(quizRandomProvider);
    _languageDetection = ref.watch(languageDetectionServiceProvider);

    // Đánh dấu hủy khi provider bị dispose (autoDispose) — để submitText
    // không truy cập ref/state sau await.
    _disposed = false;
    ref.onDispose(() => _disposed = true);

    _correctCount = 0;
    _incorrectCount = 0;
    _dueCorrectCount = 0;
    _ratingCounts.clear();
    _finished = false;
    _anyProgressSaved = false;

    try {
      final results = await Future.wait<Object>([
        _progressRepository!.fetchAll(uid: uid),
        _vocabularyRepository!.fetchAllActive(),
        _topicRepository!.fetchActiveTopics(),
      ]);
      final progressList = results[0] as List<WordProgress>;
      final active = results[1] as List<Vocabulary>;
      final topics = results[2] as List<Topic>;

      final activeTopicIds = {for (final t in topics) t.id};
      final visible = visibleVocabularies(
        activeVocabs: active,
        activeTopicIds: activeTopicIds,
      );

      _progressByWord = {for (final p in progressList) p.wordId: p};

      final pool = QuizEngine.selectQuizPool(
        progress: progressList,
        activeVocabularies: visible,
        now: _now(),
        random: _random,
      );
      if (pool.isEmpty) return const QuizEmpty();

      final questions = switch (mode) {
        QuizMode.multipleChoice => QuizEngine.buildMultipleChoiceQuestions(
            pool: pool,
            allActive: visible,
            random: _random,
          ),
        // Fill/Listening không cần đáp án nhiễu — options rỗng (P7b-2b/-3).
        QuizMode.fillBlank => [
            for (final v in pool) QuizQuestion(vocab: v, options: const []),
          ],
        QuizMode.listening => [
            for (final v in pool) QuizQuestion(vocab: v, options: const []),
          ],
      };
      // Sau khi loại từ thiếu nhiễu, nếu còn dưới ngưỡng tối thiểu → Empty.
      if (questions.length < QuizConstants.minLearnedWordsForQuiz) {
        return const QuizEmpty();
      }

      return QuizActive(
        mode: mode,
        questions: questions,
        index: 0,
        startedAt: _now().toUtc(),
        rated: <String>{},
      );
    } on Exception catch (e) {
      return QuizError(e);
    }
  }

  /// Trả lời câu hiện tại bằng [optionIndex]. Chỉ chấp nhận khi chưa trả lời
  /// (chống nhấn đúp). Không xếp lại câu sai.
  void answer(int optionIndex) {
    if (_finished) return;
    final s = state.value;
    if (s is! QuizActive) return;
    if (s.result != null) return;
    if (optionIndex < 0 || optionIndex >= s.current.options.length) return;

    final question = s.current;
    final isCorrect = QuizEngine.isCorrectAnswer(question, optionIndex);
    final now = _now().toUtc();
    final progress = _progressByWord[question.vocab.id];
    final isDue = progress != null && !progress.nextReviewDate.isAfter(now);

    final decision = QuizEngine.decideReview(
      isCorrect: isCorrect,
      isDue: isDue,
      mode: mode,
    );

    // Cập nhật FSRS chỉ khi đến hạn hoặc trả lời sai (quy tắc P7b-1).
    if (decision.applyFsrs && progress != null) {
      final updated = WordProgressMapper.applyReview(
        progress,
        wordId: question.vocab.id,
        topicId: question.vocab.topicId,
        rating: decision.rating,
        now: now,
      );
      final repo = _progressRepository;
      final uid = _uid;
      if (repo != null && uid != null) {
        _anyProgressSaved = true;
        unawaited(
          repo.save(uid: uid, progress: updated).catchError(
            (Object e, StackTrace st) {
              if (kDebugMode) {
                debugPrint(
                  'Lưu tiến độ kiểm tra thất bại (word=${question.vocab.id}): $e',
                );
              }
            },
          ),
        );
      }
    }

    if (isCorrect) {
      _correctCount++;
      if (isDue) _dueCorrectCount++;
    } else {
      _incorrectCount++;
    }
    _ratingCounts[decision.rating] = (_ratingCounts[decision.rating] ?? 0) + 1;

    state = AsyncData(QuizActive(
      mode: s.mode,
      questions: s.questions,
      index: s.index,
      startedAt: s.startedAt,
      rated: {...s.rated, question.vocab.id},
      result: AnswerFeedback(
        selectedOptionIndex: optionIndex,
        isCorrect: isCorrect,
      ),
    ));
  }

  /// Gửi chuỗi người dùng nhập cho câu Điền từ hiện tại (L15).
  ///
  /// Thứ tự: trim → nhận diện ngôn ngữ trên chuỗi GỐC (đã trim) → nếu khác
  /// 'en' trả [SubmitTextResult.notEnglish] (không tính lượt, không đổi state,
  /// không lưu FSRS, cho nhập lại) → ngược lại chuẩn hóa cả hai phía bằng
  /// normalizeForScoring rồi so sánh bằng nhau (đúng/sai), áp dụng logic như
  /// [answer]. Chống gửi đúp kể cả khi đang chờ nhận diện.
  ///
  /// Sau `await detectLanguageCode` luôn kiểm tra lại rằng controller còn sống
  /// (chưa bị hủy), phiên chưa kết thúc, vẫn ở đúng câu và chưa có kết quả —
  /// nếu không còn hợp lệ thì trả [SubmitTextResult.ignored] mà không lưu,
  /// không gán state.
  Future<SubmitTextResult> submitText(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return SubmitTextResult.empty;

    if (_finished) return SubmitTextResult.ignored;
    final s = state.value;
    if (s is! QuizActive) return SubmitTextResult.ignored;
    if (s.result != null || s.fillResult != null) return SubmitTextResult.ignored;
    if (mode != QuizMode.fillBlank && mode != QuizMode.listening) {
      return SubmitTextResult.ignored;
    }
    if (_textSubmitting) return SubmitTextResult.busy;

    _textSubmitting = true;
    final detection = _languageDetection;
    final question = s.current;
    final answerIndex = s.index;
    try {
      if (detection == null) return SubmitTextResult.ignored;
      final lang = await detection.detectLanguageCode(trimmed);

      // Kiểm tra lại sau await: controller còn sống, phiên chưa kết thúc,
      // vẫn ở đúng câu và chưa có kết quả.
      if (_disposed || _finished) return SubmitTextResult.ignored;
      final current = state.value;
      if (current is! QuizActive) return SubmitTextResult.ignored;
      if (current.index != answerIndex) return SubmitTextResult.ignored;
      if (current.result != null || current.fillResult != null) {
        return SubmitTextResult.ignored;
      }

      if (lang != 'en') return SubmitTextResult.notEnglish;

      final normalizedInput = normalizeForScoring(trimmed);
      final normalizedTarget = normalizeForScoring(question.vocab.word);
      final isCorrect = normalizedInput == normalizedTarget;

      final now = _now().toUtc();
      final progress = _progressByWord[question.vocab.id];
      final isDue = progress != null && !progress.nextReviewDate.isAfter(now);

      final decision = QuizEngine.decideReview(
        isCorrect: isCorrect,
        isDue: isDue,
        mode: mode,
      );

      // Cập nhật FSRS chỉ khi đến hạn hoặc trả lời sai (quy tắc P7b-1).
      if (decision.applyFsrs && progress != null) {
        final updated = WordProgressMapper.applyReview(
          progress,
          wordId: question.vocab.id,
          topicId: question.vocab.topicId,
          rating: decision.rating,
          now: now,
        );
        final repo = _progressRepository;
        final uid = _uid;
        if (repo != null && uid != null) {
          _anyProgressSaved = true;
          unawaited(
            repo.save(uid: uid, progress: updated).catchError(
              (Object e, StackTrace st) {
                if (kDebugMode) {
                  debugPrint(
                    'Lưu tiến độ kiểm tra thất bại (word=${question.vocab.id}): $e',
                  );
                }
              },
            ),
          );
        }
      }

      if (isCorrect) {
        _correctCount++;
        if (isDue) _dueCorrectCount++;
      } else {
        _incorrectCount++;
      }
      _ratingCounts[decision.rating] =
          (_ratingCounts[decision.rating] ?? 0) + 1;

      state = AsyncData(QuizActive(
        mode: s.mode,
        questions: s.questions,
        index: s.index,
        startedAt: s.startedAt,
        rated: {...s.rated, question.vocab.id},
        fillResult: FillFeedback(
          typedText: trimmed,
          isCorrect: isCorrect,
        ),
      ));
      return SubmitTextResult.accepted;
    } finally {
      _textSubmitting = false;
    }
  }

  /// Chuyển sang câu kế tiếp (chỉ khi câu hiện tại đã trả lời).
  void continueNext() {
    if (_finished) return;
    final s = state.value;
    if (s is! QuizActive) return;
    if (s.result == null && s.fillResult == null) return;

    if (s.index + 1 >= s.total) {
      _finish(s.rated.length, s.startedAt);
      return;
    }
    state = AsyncData(QuizActive(
      mode: s.mode,
      questions: s.questions,
      index: s.index + 1,
      startedAt: s.startedAt,
      rated: s.rated,
    ));
  }

  /// Thoát giữa chừng: nếu đã trả lời ≥ 1 câu thì đẩy SessionSummary vào sink
  /// (một lần duy nhất mỗi phiên).
  void exitEarly() {
    if (_finished) return;
    final s = state.value;
    if (s is! QuizActive) return;
    final studied = s.rated.length;
    if (studied < 1) return;
    _finished = true;
    _acceptOnce(SessionSummary(
      startedAt: s.startedAt,
      finishedAt: _now().toUtc(),
      wordsStudied: studied,
      correctCount: _correctCount,
      incorrectCount: _incorrectCount,
      dueCorrectCount: _dueCorrectCount,
      ratingCounts: _ratingCounts,
      sessionType: SessionType.quiz,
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
      dueCorrectCount: _dueCorrectCount,
      ratingCounts: _ratingCounts,
      sessionType: SessionType.quiz,
    );
    state = AsyncData(QuizCompleted(summary));
    _acceptOnce(summary);
  }

  void _acceptOnce(SessionSummary summary) {
    final sink = _sink;
    if (sink == null) return;
    unawaited(
      sink.accept(summary).catchError(
        (Object e, StackTrace st) {
          if (kDebugMode) {
            debugPrint('Đẩy SessionSummary thất bại: $e');
          }
        },
      ),
    );
  }
}
