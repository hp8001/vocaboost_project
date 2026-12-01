import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/leaderboard_entry.dart';

/// Đọc bảng xếp hạng — collection công khai `leaderboard/{uid}` (chỉ đọc).
///
/// Client KHÔNG ghi collection này (firestore.rules chặn create/update); điểm do
/// script `tools/leaderboard_sync.py` ghi bằng Admin SDK (QĐ3, plan v33).
abstract class LeaderboardRepository {
  Future<List<LeaderboardEntry>> fetchTop20();
}

class FirestoreLeaderboardRepository implements LeaderboardRepository {
  FirestoreLeaderboardRepository(this.firestore);

  final FirebaseFirestore firestore;

  static const _timeout = Duration(seconds: 20);

  @override
  Future<List<LeaderboardEntry>> fetchTop20() async {
    final snapshot = await firestore
        .collection('leaderboard')
        .orderBy('weeklyXP', descending: true)
        .limit(20)
        .get()
        .timeout(
          _timeout,
          onTimeout: () => throw StateError(
            'Không thể kết nối Firestore (20s) khi đọc bảng xếp hạng.',
          ),
        );

    final entries = <LeaderboardEntry>[];
    for (final doc in snapshot.docs) {
      // Đổi Timestamp → DateTime TRƯỚC LeaderboardEntry.fromMap (domain chỉ hiểu
      // DateTime UTC). Bản ghi hỏng (thiếu trường / sai kiểu) bị bỏ qua,
      // không làm sập toàn bảng.
      final converted = <String, dynamic>{};
      for (final entry in doc.data().entries) {
        converted[entry.key] = entry.value is Timestamp
            ? (entry.value as Timestamp).toDate()
            : entry.value;
      }
      try {
        entries.add(LeaderboardEntry.fromMap(converted));
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      }
    }
    return entries;
  }
}
