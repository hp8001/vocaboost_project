import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/pronunciation_constants.dart';
import '../../../../core/services/ml_kit_language_detection_service.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../learning/domain/progress_repository.dart';
import '../../../learning/domain/session_summary.dart';
import '../../../learning/domain/study_session_sink.dart';
import '../../../learning/domain/word_progress.dart';
import '../../../learning/presentation/providers/learning_providers.dart';
import '../../../learning/presentation/providers/quiz_providers.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../../vocabulary/domain/topic_repository.dart';
import '../../../vocabulary/domain/visible_vocabularies.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../../vocabulary/domain/vocabulary_repository.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../data/speech_to_text_service.dart';
import '../../domain/pronunciation_attempt.dart';
import '../../domain/pronunciation_gate.dart';
import '../../domain/pronunciation_word_selector.dart';
import '../../domain/pronunciation_xp.dart';
import '../../domain/speech_recognition_result.dart';
import '../../domain/speech_recognition_service.dart';

/// Controller phiên Luyện phát âm (P9-3a; P9-4 thêm lưu điểm/XP/phiên
/// pronunciation/huy hiệu).
final pronunciationControllerProvider =
    AsyncNotifierProvider.autoDispose<PronunciationController, PronunciationState>(
  PronunciationController.new,
);

/// Phiên luyện phát âm riêng một từ (route /pronunciation/word/:wordId) —
/// dùng chung [PronunciationController] với onlyWordId, khóa theo wordId.
final pronunciationWordControllerProvider =
    AsyncNotifierProvider.autoDispose.family<PronunciationController, PronunciationState, String>(
  (wordId) => PronunciationController(onlyWordId: wordId),
);

/// Trạng thái màn Luyện phát âm (L06).
sealed class PronunciationState {
  const PronunciationState();
}

class PronunciationLoading extends PronunciationState {
  const PronunciationLoading();
}

class PronunciationError extends PronunciationState {
  const PronunciationError(this.error);

  final Object error;
}

/// Chưa có từ nào đã học (danh sách luyện rỗng).
class PronunciationEmpty extends PronunciationState {
  const PronunciationEmpty();
}

/// Pha trong một từ đang luyện.
enum PronunciationPhase {
  ready,
  listening,
  evaluating,
  result,
  retry,
  speechProblem,
}

/// Lý do yêu cầu đọc lại ([PronunciationPhase.retry]).
enum RetryReason {
  lowConfidence,
  noSpeech,
  notEnglish,
}

/// Loại lỗi dịch vụ ([PronunciationPhase.speechProblem]).
enum SpeechProblemType {
  permissionDenied,
  unavailable,
  localeUnavailable,
  failure,
}

/// Trạng thái đang luyện một danh sách từ.
class PronunciationActive extends PronunciationState {
  const PronunciationActive({
    required this.words,
    required this.index,
    required this.phase,
    required this.startedAt,
    this.attempt,
    this.languageUndetermined = false,
    this.retryReason,
    this.speechProblemType,
    this.speechProblemMessage,
  });

  final List<Vocabulary> words;
  final int index;
  final PronunciationPhase phase;
  final DateTime startedAt;
  final ScoredAttempt? attempt;
  final bool languageUndetermined;
  final RetryReason? retryReason;
  final SpeechProblemType? speechProblemType;
  final String? speechProblemMessage;

  Vocabulary get current => words[index];
  int get total => words.length;
}

/// Hết danh sách (phiên đã hoàn tất).
class PronunciationCompleted extends PronunciationState {
  const PronunciationCompleted();
}

class PronunciationController extends AsyncNotifier<PronunciationState> {
  PronunciationController({this.onlyWordId});

  /// Khi khác null: chỉ luyện đúng từ này từ màn chi tiết từ.
  final String? onlyWordId;

  ProgressRepository? _progressRepository;
  VocabularyRepository? _vocabularyRepository;
  TopicRepository? _topicRepository;
  TtsService? _tts;
  SpeechRecognitionService? _speech;
  MlKitLanguageDetectionService? _mlKit;
  DateTime Function() _now = DateTime.now;
  math.Random _random = math.Random();

  bool _disposed = false;
  bool _listening = false;
  bool _cancelRequested = false;

  StudySessionSink? _sink;
  String? _uid;
  bool _finished = false;
  Map<String, int> _previousBestByWord = {};
  final Map<String, int> _sessionBestByWord = {};
  final Set<String> _scoredWords = {};

  @override
  Future<PronunciationState> build() async {
    final auth = ref.watch(authStateProvider);
    final uid = auth.value;
    if (uid == null) {
      return auth.hasValue
          ? PronunciationError(StateError('Chưa đăng nhập.'))
          : const PronunciationLoading();
    }

    _uid = uid;
    _progressRepository = ref.watch(progressRepositoryProvider);
    _vocabularyRepository = ref.watch(vocabularyRepositoryProvider);
    _topicRepository = ref.watch(topicRepositoryProvider);
    _tts = ref.watch(ttsServiceProvider);
    _speech = ref.watch(speechRecognitionServiceProvider);
    _mlKit = ref.watch(mlKitLanguageDetectionServiceProvider);
    _now = ref.read(nowProvider);
    _random = ref.read(quizRandomProvider);
    _sink = ref.watch(studySessionSinkProvider);

    _disposed = false;
    _listening = false;
    _cancelRequested = false;
    _finished = false;
    _sessionBestByWord.clear();
    _scoredWords.clear();
    _previousBestByWord = {};
    ref.onDispose(() {
      _disposed = true;
      final speech = _speech;
      final tts = _tts;
      if (speech != null) unawaited(speech.cancel().catchError((_) {}));
      if (tts != null) unawaited(tts.stop().catchError((_) {}));
    });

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

      // Ghi nhớ kỷ lục phát âm (điểm đã làm tròn) của từng từ TRƯỚC phiên —
      // để tính XP tăng thêm và không hạ kỷ lục khi lưu.
      _previousBestByWord = {
        for (final p in progressList) p.wordId: p.pronunciationBestScore.round(),
      };

      final selected = selectPronunciationWords(
        progress: progressList,
        activeVocabularies: visible,
        random: _random,
      );
      final List<Vocabulary> words;
      if (onlyWordId == null) {
        words = selected;
      } else {
        final target = selected.where((v) => v.id == onlyWordId).firstOrNull;
        words = target == null ? const [] : [target];
      }
      if (words.isEmpty) return const PronunciationEmpty();

      return PronunciationActive(
        words: words,
        index: 0,
        phase: PronunciationPhase.ready,
        startedAt: _now().toUtc(),
      );
    } on Exception catch (e) {
      return PronunciationError(e);
    }
  }

  /// Phát âm mẫu từ hiện tại. Bỏ qua khi đang listening/evaluating.
  void playSample() {
    if (_disposed) return;
    final s = state.value;
    if (s is! PronunciationActive) return;
    if (s.phase == PronunciationPhase.listening ||
        s.phase == PronunciationPhase.evaluating) {
      return;
    }
    final tts = _tts;
    if (tts == null) return;
    unawaited(
      tts.speak(s.current.word).catchError((Object e, StackTrace st) {
        if (kDebugMode) {
          debugPrint('TTS speak lỗi: $e');
        }
      }),
    );
  }

  /// Bắt đầu một lượt nghe + chấm. Thứ tự theo plan step1–step11.
  Future<void> startListening() async {
    if (_disposed) return;
    final s = state.value;
    if (s is! PronunciationActive) return;
    if (_listening) return; // chống bấm đúp
    if (s.phase != PronunciationPhase.ready &&
        s.phase != PronunciationPhase.retry &&
        s.phase != PronunciationPhase.speechProblem &&
        s.phase != PronunciationPhase.result) {
      return;
    }

    _listening = true;
    _cancelRequested = false;

    final tts = _tts;
    final speech = _speech;
    final mlKit = _mlKit;

    try {
      // Dừng TTS trước khi nghe — tránh micro thu tiếng mẫu.
      if (tts != null) {
        try {
          await tts.stop();
        } catch (e) {
          if (kDebugMode) debugPrint('TTS stop lỗi: $e');
        }
      }
      if (_disposed) return;

      state = AsyncData(_rebuild(s, phase: PronunciationPhase.listening));

      if (speech == null) {
        _speechProblem(
          s,
          SpeechProblemType.failure,
          message: 'Dịch vụ nhận dạng giọng nói chưa sẵn sàng.',
        );
        return;
      }

      final outcome = await speech.listenOnce();

      if (_disposed) return;
      if (_cancelRequested) {
        _backToReady(s);
        return;
      }

      switch (outcome) {
        case NoSpeechOutcome():
          _logTurn(
            target: s.current.word,
            recognized: '-',
            hasConfidenceRating: false,
            confidenceGate: '-',
            langCode: '-',
            languageGate: '-',
            extra: 'outcome=noSpeech',
          );
          _retry(s, RetryReason.noSpeech);
        case PermissionDeniedOutcome():
          _speechProblem(s, SpeechProblemType.permissionDenied);
        case UnavailableOutcome(:final detail):
          if (kDebugMode) debugPrint('Pronunciation unavailable: $detail');
          _speechProblem(s, SpeechProblemType.unavailable, message: detail);
        case LocaleUnavailableOutcome():
          _speechProblem(s, SpeechProblemType.localeUnavailable);
        case FailureOutcome(:final message):
          _speechProblem(s, SpeechProblemType.failure, message: message);
        case SpeechRecognitionSuccess(
            :final recognizedWords,
            :final confidence,
            :final hasConfidenceRating,
          ):
          state = AsyncData(_rebuild(s, phase: PronunciationPhase.evaluating));

          final confidenceResult = evaluateConfidenceGate(
            hasConfidenceRating: hasConfidenceRating,
            confidence: confidence ?? 0,
          );
          if (confidenceResult == ConfidenceGateResult.rejectLowConfidence) {
            _logTurn(
              target: s.current.word,
              recognized: recognizedWords,
              confidence: confidence,
              hasConfidenceRating: hasConfidenceRating,
              confidenceGate: confidenceResult.name,
              langCode: '-',
              languageGate: '-',
              extra: 'retry=lowConfidence',
            );
            _retry(s, RetryReason.lowConfidence);
            return;
          }

          if (mlKit == null) {
            _speechProblem(
              s,
              SpeechProblemType.failure,
              message: 'ML Kit Language ID chưa sẵn sàng.',
            );
            return;
          }

          // ML Kit chạy trên chuỗi GỐC recognizedWords (chưa chuẩn hóa — xem
          // chú thích normalize_text.dart).
          final langCode = await mlKit.detectLanguageCode(recognizedWords);

          if (_disposed) return;
          if (_cancelRequested) {
            _backToReady(s);
            return;
          }

          final languageResult = evaluateLanguageGate(langCode);
          if (languageResult == LanguageGateResult.rejectNotEnglish) {
            _logTurn(
              target: s.current.word,
              recognized: recognizedWords,
              confidence: confidence,
              hasConfidenceRating: hasConfidenceRating,
              confidenceGate: confidenceResult.name,
              langCode: langCode,
              languageGate: languageResult.name,
              extra: 'retry=notEnglish',
            );
            _retry(s, RetryReason.notEnglish);
            return;
          }
          final languageUndetermined =
              languageResult == LanguageGateResult.passUndetermined;

          final attempt = scorePronunciationAttempt(
            target: s.current.word,
            recognizedWords: recognizedWords,
          );
          _recordScoredAttempt(
            wordId: s.current.id,
            score: attempt.score,
            confidence: confidence,
            hasConfidenceRating: hasConfidenceRating,
          );
          state = AsyncData(_rebuild(
            s,
            phase: PronunciationPhase.result,
            attempt: attempt,
            languageUndetermined: languageUndetermined,
            clearRetry: true,
            clearSpeechProblem: true,
          ));

          _logTurn(
            target: s.current.word,
            recognized: recognizedWords,
            confidence: confidence,
            hasConfidenceRating: hasConfidenceRating,
            confidenceGate: confidenceResult.name,
            langCode: langCode,
            languageGate: languageResult.name,
            score: attempt.score,
            tier: attempt.tier.name,
            extraWordsIgnored: attempt.ignoredWordCount,
            extra: languageUndetermined ? 'languageUndetermined=true' : null,
          );
      }
    } catch (e) {
      if (!_disposed) {
        if (_cancelRequested) {
          _backToReady(s);
        } else {
          if (kDebugMode) debugPrint('Pronunciation error: $e');
          _speechProblem(s, SpeechProblemType.failure, message: '$e');
        }
      }
    } finally {
      _listening = false;
    }
  }

  /// Hủy lượt nghe đang chờ. Chỉ có tác dụng khi đang ở pha listening.
  Future<void> cancelListening() async {
    if (_disposed) return;
    final s = state.value;
    if (s is! PronunciationActive) return;
    if (s.phase != PronunciationPhase.listening) return;

    _cancelRequested = true;
    final speech = _speech;
    if (speech != null) {
      try {
        await speech.cancel();
      } catch (e) {
        if (kDebugMode) debugPrint('SpeechToTextService.cancel: $e');
      }
    }
  }

  /// Quay về pha ready (đọc lại / thử lại).
  void retry() {
    if (_disposed) return;
    final s = state.value;
    if (s is! PronunciationActive) return;
    if (s.phase == PronunciationPhase.listening ||
        s.phase == PronunciationPhase.evaluating) {
      return;
    }
    _backToReady(s);
  }

  /// Sang từ kế tiếp (chỉ khi đang hiện kết quả); hết danh sách → Completed.
  void next() {
    if (_disposed) return;
    final s = state.value;
    if (s is! PronunciationActive) return;
    if (s.phase != PronunciationPhase.result) return;

    if (s.index + 1 >= s.total) {
      _finish(s.startedAt);
      state = const AsyncData(PronunciationCompleted());
      return;
    }
    state = AsyncData(PronunciationActive(
      words: s.words,
      index: s.index + 1,
      phase: PronunciationPhase.ready,
      startedAt: s.startedAt,
    ));
  }

  /// Thoát giữa chừng: nếu đã có ≥ 1 từ được chấm thành công thì đẩy SessionSummary
  /// loại pronunciation vào sink (một lần duy nhất mỗi phiên).
  void exitEarly() {
    if (_disposed) return;
    if (_finished) return;
    final s = state.value;
    if (s is! PronunciationActive) return;
    _finish(s.startedAt);
  }

  /// Ghi nhận một lượt chấm thành công cho [wordId]: cập nhật điểm tốt nhất của
  /// phiên và lưu xuống word_progress (nếu có kỷ lục mới HOẶC confidence mới) —
  /// tuyệt đối không hạ kỷ lục đang lưu.
  void _recordScoredAttempt({
    required String wordId,
    required int score,
    double? confidence,
    required bool hasConfidenceRating,
  }) {
    final previousBest = _previousBestByWord[wordId] ?? 0;
    final sessionBest = math.max(_sessionBestByWord[wordId] ?? 0, score);
    _sessionBestByWord[wordId] = sessionBest;
    _scoredWords.add(wordId);

    final recordBest = math.max(sessionBest, previousBest);
    final repo = _progressRepository;
    final uid = _uid;
    if (repo == null || uid == null) return;
    if (recordBest <= previousBest && !hasConfidenceRating) return;
    unawaited(
      repo
          .savePronunciation(
            uid: uid,
            wordId: wordId,
            bestScore: recordBest.toDouble(),
            confidence: hasConfidenceRating ? confidence : null,
          )
          .catchError((Object e, StackTrace st) {
            if (kDebugMode) {
              debugPrint('Lưu điểm phát âm thất bại (word=$wordId): $e');
            }
          }),
    );
  }

  /// Kết thúc phiên: dựng SessionSummary loại pronunciation và đẩy vào sink đúng
  /// MỘT lần (nếu có ≥ 1 từ đã chấm thành công).
  void _finish(DateTime startedAt) {
    if (_finished) return;
    if (_scoredWords.isEmpty) return;
    _finished = true;

    var correctCount = 0;
    var incorrectCount = 0;
    var pronunciationXp = 0;
    var bestScore = 0;
    for (final wordId in _scoredWords) {
      final sessionBest = _sessionBestByWord[wordId]!;
      final previousBest = _previousBestByWord[wordId] ?? 0;
      pronunciationXp += pronunciationXpForWord(
        previousBestScore: previousBest,
        sessionBestScore: sessionBest,
      );
      if (sessionBest >= PronunciationConstants.minPassScore) {
        correctCount++;
      } else {
        incorrectCount++;
      }
      if (sessionBest > bestScore) bestScore = sessionBest;
    }

    final summary = SessionSummary(
      startedAt: startedAt,
      finishedAt: _now().toUtc(),
      wordsStudied: _scoredWords.length,
      correctCount: correctCount,
      incorrectCount: incorrectCount,
      ratingCounts: const {},
      sessionType: SessionType.pronunciation,
      pronunciationXp: pronunciationXp,
      bestPronunciationScore: bestScore,
    );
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

  PronunciationActive _rebuild(
    PronunciationActive s, {
    PronunciationPhase? phase,
    ScoredAttempt? attempt,
    bool clearAttempt = false,
    bool? languageUndetermined,
    RetryReason? retryReason,
    bool clearRetry = false,
    SpeechProblemType? speechProblemType,
    String? speechProblemMessage,
    bool clearSpeechProblem = false,
  }) {
    return PronunciationActive(
      words: s.words,
      index: s.index,
      phase: phase ?? s.phase,
      attempt: clearAttempt ? null : (attempt ?? s.attempt),
      languageUndetermined: languageUndetermined ?? s.languageUndetermined,
      retryReason: clearRetry ? null : (retryReason ?? s.retryReason),
      speechProblemType:
          clearSpeechProblem ? null : (speechProblemType ?? s.speechProblemType),
      speechProblemMessage: clearSpeechProblem
          ? null
          : (speechProblemMessage ?? s.speechProblemMessage),
      startedAt: s.startedAt,
    );
  }

  void _backToReady(PronunciationActive s) {
    state = AsyncData(_rebuild(
      s,
      phase: PronunciationPhase.ready,
      clearAttempt: true,
      clearRetry: true,
      clearSpeechProblem: true,
    ));
  }

  void _retry(PronunciationActive s, RetryReason reason) {
    state = AsyncData(_rebuild(
      s,
      phase: PronunciationPhase.retry,
      clearAttempt: true,
      clearSpeechProblem: true,
      retryReason: reason,
    ));
  }

  void _speechProblem(
    PronunciationActive s,
    SpeechProblemType type, {
    String? message,
  }) {
    state = AsyncData(_rebuild(
      s,
      phase: PronunciationPhase.speechProblem,
      clearAttempt: true,
      clearRetry: true,
      speechProblemType: type,
      speechProblemMessage: message,
    ));
  }

  void _logTurn({
    required String target,
    required String recognized,
    double? confidence,
    required bool hasConfidenceRating,
    required String confidenceGate,
    required String langCode,
    required String languageGate,
    int? score,
    String? tier,
    int? extraWordsIgnored,
    String? extra,
  }) {
    if (!kDebugMode) return;
    final buf = StringBuffer()
      ..write('PronunciationTurn: target=$target | recognized="$recognized"')
      ..write(' | confidence=${confidence ?? '-'}')
      ..write(' | hasConfidenceRating=$hasConfidenceRating')
      ..write(' | confidenceGate=$confidenceGate')
      ..write(' | language=$langCode | languageGate=$languageGate')
      ..write(' | extraWordsIgnored=${extraWordsIgnored ?? '-'}');
    if (score != null) buf.write(' | score=$score | tier=$tier');
    if (extra != null) buf.write(' | $extra');
    debugPrint(buf.toString());
  }
}
