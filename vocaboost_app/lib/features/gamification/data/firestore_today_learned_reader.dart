import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/date_utils.dart';

/// Đọc số từ đã học trong ngày (theo giờ Việt Nam UTC+7) từ các phiên `learn`.
///
/// Truy vấn chỉ dùng **DUY NHẤT** điều kiện `date >= startOfVietnamDayUtc(now)`
/// để tránh cần composite index; lọc `sessionType == 'learn'` và cộng
/// `wordsStudied` ở phía client (firestore.rules không tự lọc dữ liệu).
abstract class TodayLearnedReader {
  Future<int> learnedToday({required String uid, required DateTime now});
}

class FirestoreTodayLearnedReader implements TodayLearnedReader {
  FirestoreTodayLearnedReader(this.firestore);

  final FirebaseFirestore firestore;

  @override
  Future<int> learnedToday({required String uid, required DateTime now}) async {
    final start = startOfVietnamDayUtc(now);
    final snapshot = await firestore
        .collection('users')
        .doc(uid)
        .collection('sessions')
        .where('date', isGreaterThanOrEqualTo: start)
        .get();

    var total = 0;
    for (final doc in snapshot.docs) {
      final data = doc.data();
      if (data['sessionType'] != 'learn') continue;
      final words = data['wordsStudied'];
      if (words is int) total += words;
    }
    return total;
  }
}
