import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;

import '../domain/progress_repository.dart';
import '../domain/word_progress.dart';
import 'progress_timestamp_codec.dart';

/// Cài đặt [ProgressRepository] trên Cloud Firestore.
class FirestoreProgressRepository implements ProgressRepository {
  FirestoreProgressRepository({required this.firestore});

  final FirebaseFirestore firestore;

  /// Trạng thái hợp lệ được lưu trong schema (new không bao giờ được lưu).
  static const Set<String> _knownStates = {'learning', 'review', 'relearning'};

  @override
  Future<Map<String, WordProgress>> fetchByTopic({
    required String uid,
    required String topicId,
  }) async {
    final snapshot = await firestore
        .collection('users')
        .doc(uid)
        .collection('word_progress')
        .where('topicId', isEqualTo: topicId)
        .get();

    final result = <String, WordProgress>{};
    for (final p in _parseDocs(snapshot.docs)) {
      result[p.wordId] = p;
    }
    return result;
  }

  @override
  Future<List<WordProgress>> fetchDue({
    required String uid,
    required DateTime now,
  }) async {
    final snapshot = await firestore
        .collection('users')
        .doc(uid)
        .collection('word_progress')
        .where(
          'nextReviewDate',
          isLessThanOrEqualTo: Timestamp.fromDate(now.toUtc()),
        )
        .orderBy('nextReviewDate')
        .get();
    return _parseDocs(snapshot.docs);
  }

  @override
  Future<List<WordProgress>> fetchAll({required String uid}) async {
    final snapshot = await firestore
        .collection('users')
        .doc(uid)
        .collection('word_progress')
        .get();
    return _parseDocs(snapshot.docs);
  }

  @override
  Future<void> save({required String uid, required WordProgress progress}) async {
    final data = progress.toMap()
      ..['wordId'] = progress.wordId
      ..['nextReviewDate'] = dateTimeToTimestamp(progress.nextReviewDate)
      ..['lastReviewDate'] = progress.lastReviewDate != null
          ? dateTimeToTimestamp(progress.lastReviewDate!)
          : null;
    await firestore
        .collection('users')
        .doc(uid)
        .collection('word_progress')
        .doc(progress.wordId)
        .set(data);
  }

  @override
  Future<void> savePronunciation({
    required String uid,
    required String wordId,
    required double bestScore,
    required double? confidence,
  }) async {
    final data = <String, dynamic>{'pronunciationBestScore': bestScore};
    if (confidence != null) {
      data['lastPronunciationConfidence'] = confidence;
    }
    await firestore
        .collection('users')
        .doc(uid)
        .collection('word_progress')
        .doc(wordId)
        .update(data);
  }

  /// Parse chung: bỏ qua state lạ / doc sai định dạng (không crash).
  List<WordProgress> _parseDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final result = <WordProgress>[];
    for (final doc in docs) {
      try {
        final raw = doc.data();
        final state = raw['state'];
        if (state is! String || !_knownStates.contains(state)) {
          if (kDebugMode) {
            debugPrint('Bỏ qua word_progress state lạ: ${doc.id} (state=$state)');
          }
          continue;
        }
        final map = Map<String, dynamic>.from(raw)
          ..['wordId'] = doc.id
          ..['nextReviewDate'] = timestampToDateTimeUtc(raw['nextReviewDate'])
          ..['lastReviewDate'] = timestampToDateTimeUtc(raw['lastReviewDate']);
        result.add(WordProgress.fromMap(map));
      } on FormatException catch (e) {
        if (kDebugMode) {
          debugPrint('Bỏ qua word_progress không phân tích được: ${doc.id} ($e)');
        }
      }
    }
    return result;
  }
}
