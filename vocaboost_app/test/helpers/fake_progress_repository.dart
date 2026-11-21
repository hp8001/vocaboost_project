import 'dart:async';

import 'package:vocaboost_app/features/learning/domain/progress_repository.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';

/// Fake [ProgressRepository] cho test controller (P7a-1).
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
  Future<void> save({required String uid, required WordProgress progress}) async {
    saveStarted = true;
    final gate = saveGate;
    if (gate != null) await gate.future;
    final e = saveErrorToThrow;
    if (e != null) throw e;
    saved.add(progress);
  }
}
