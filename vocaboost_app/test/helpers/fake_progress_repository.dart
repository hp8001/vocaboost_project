import 'dart:async';

import 'package:vocaboost_app/features/learning/domain/progress_repository.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';

/// Fake [ProgressRepository] cho test controller (P7a-1 / P7a-2).
class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository({this.progressByWord = const {}, this.errorToThrow});

  Map<String, WordProgress> progressByWord;
  Object? errorToThrow;
  Object? saveErrorToThrow;

  /// Nếu khác null, save sẽ chờ completer này rồi mới hoàn tất
  /// (để test hủy controller khi lệnh lưu còn chờ).
  Completer<void>? saveGate;
  bool saveStarted = false;

  final List<WordProgress> saved = [];
  int fetchByTopicCalls = 0;
  int fetchDueCalls = 0;
  int fetchAllCalls = 0;

  @override
  Future<Map<String, WordProgress>> fetchByTopic({
    required String uid,
    required String topicId,
  }) async {
    fetchByTopicCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    return progressByWord;
  }

  @override
  Future<List<WordProgress>> fetchDue({
    required String uid,
    required DateTime now,
  }) async {
    fetchDueCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    final due = progressByWord.values
        .where((p) => !p.nextReviewDate.isAfter(now.toUtc()))
        .toList()
      ..sort((a, b) => a.nextReviewDate.compareTo(b.nextReviewDate));
    return due;
  }

  @override
  Future<List<WordProgress>> fetchAll({required String uid}) async {
    fetchAllCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    return progressByWord.values.toList();
  }

  @override
  Future<void> save({required String uid, required WordProgress progress}) async {
    saveStarted = true;
    final gate = saveGate;
    if (gate != null) await gate.future;
    final e = saveErrorToThrow;
    if (e != null) throw e;
    saved.add(progress);
  }

  @override
  Future<void> savePronunciation({
    required String uid,
    required String wordId,
    required double bestScore,
    required double? confidence,
  }) async {
    final e = saveErrorToThrow;
    if (e != null) throw e;
    pronunciationSaved.add((
      uid: uid,
      wordId: wordId,
      bestScore: bestScore,
      confidence: confidence,
    ));
  }

  /// Các lần gọi savePronunciation (thứ tự gọi), phục vụ test P9-4.
  final List<
      ({String uid, String wordId, double bestScore, double? confidence})>
      pronunciationSaved = [];
}
