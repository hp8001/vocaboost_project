import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;

import '../../../core/constants/statistics_constants.dart';
import '../domain/study_session.dart';
import '../domain/study_session_reader.dart';

/// Cài đặt [StudySessionReader] trên Cloud Firestore.
class FirestoreStudySessionReader implements StudySessionReader {
  FirestoreStudySessionReader({required this.firestore});

  final FirebaseFirestore firestore;

  @override
  Future<List<StudySession>> fetchSince({
    required String uid,
    required DateTime since,
  }) async {
    final snapshot = await firestore
        .collection('users')
        .doc(uid)
        .collection('sessions')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(since.toUtc()))
        .orderBy('date', descending: true)
        .limit(StatisticsConstants.studySessionsFetchLimit)
        .get();

    // Đảo ngược: limit (giảm dần) cắt phần CŨ → kết quả trả về tăng dần.
    final result = <StudySession>[];
    for (final doc in snapshot.docs.reversed) {
      final parsed = _tryParse(doc.data());
      if (parsed == null) continue;
      result.add(parsed);
    }
    return result;
  }

  @override
  Future<DateTime?> fetchFirstSessionDate({required String uid}) async {
    final snapshot = await firestore
        .collection('users')
        .doc(uid)
        .collection('sessions')
        .orderBy('date')
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    return _tryParse(snapshot.docs.first.data())?.date;
  }

  /// Parse một phiên; trả null (bỏ qua, không crash) khi thiếu field/sai kiểu.
  StudySession? _tryParse(Map<String, dynamic> raw) {
    try {
      final date = raw['date'];
      DateTime? dateUtc;
      if (date is Timestamp) {
        dateUtc = date.toDate().toUtc();
      } else if (date is DateTime) {
        dateUtc = date.toUtc();
      }
      if (dateUtc == null) return null;
      final map = Map<String, dynamic>.from(raw)..['date'] = dateUtc;
      return StudySession.fromMap(map);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Bỏ qua session không phân tích được: $e');
      }
      return null;
    }
  }
}
