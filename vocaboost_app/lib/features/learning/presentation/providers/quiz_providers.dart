import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/quiz_constants.dart';
import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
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

/// Kết quả trả lời câu hiện tại (null khi chưa trả lời).
class AnswerFeedback {
  const AnswerFeedback({required this.selectedOptionIndex, required this.isCorrect});

  final int selectedOptionIndex;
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
  });

  final QuizMode mode;
  final List<QuizQuestion> questions;
  final int index;
  final DateTime startedAt;

  /// Các wordId đã được trả lời (mỗi từ chỉ trả lời một lần/phiên).
  final Set<String> rated;

  /// Kết quả câu hiện tại (null = chưa trả lời).
  final AnswerFeedback? result;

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
  StudySessionSink? _sink;
  DateTime Function() _now = DateTime.now;
  math.Random _random = math.Random();

  Map<String, WordProgress> _progressByWord = {};

  int _correctCount = 0;
  int _incorrectCount = 0;
  final Map<int, int> _ratingCounts = {};
  bool _finished = false;
  bool _anyProgressSaved = false;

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
    _sink = ref.watch(studySessionSinkProvider);
    _now = ref.read(nowProvider);
    _random = ref.read(quizRandomProvider);

    _correctCount = 0;
    _incorrectCount = 0;
    _ratingCounts.clear();
    _finished = false;
    _anyProgressSaved = false;

    try {
      final results = await Future.wait<Object>([
        _progressRepository!.fetchAll(uid: uid),
        _vocabularyRepository!.fetchAllActive(),
      ]);
      final progressList = results[0] as List<WordProgress>;
      final active = results[1] as List<Vocabulary>;

      _progressByWord = {for (final p in progressList) p.wordId: p};

      final pool = QuizEngine.selectQuizPool(
        progress: progressList,
        activeVocabularies: active,
        now: _now(),
        random: _random,
      );
      if (pool.isEmpty) return const QuizEmpty();

      final questions = switch (mode) {
        QuizMode.multipleChoice => QuizEngine.buildMultipleChoiceQuestions(
            pool: pool,
            allActive: active,
            random: _random,
          ),
        QuizMode.fillBlank || QuizMode.listening =>
          throw StateError('Chế độ ${mode.name} chưa được hỗ trợ.'),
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

  /// Chuyển sang câu kế tiếp (chỉ khi câu hiện tại đã trả lời).
  void continueNext() {
    if (_finished) return;
    final s = state.value;
    if (s is! QuizActive) return;
    if (s.result == null) return;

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
