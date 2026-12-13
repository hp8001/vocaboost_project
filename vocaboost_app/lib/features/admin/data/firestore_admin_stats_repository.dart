import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/date_utils.dart';
import '../domain/admin_stats_repository.dart';

class FirestoreAdminStatsRepository implements AdminStatsRepository {
  FirestoreAdminStatsRepository(this.firestore);

  final FirebaseFirestore firestore;

  @override
  Future<AdminOverview> fetchOverview({required DateTime now}) async {
    final startToday = startOfVietnamDayUtc(now);

    final usersCount = await firestore.collection('users').count().get();
    final vocabCount = await firestore.collection('vocabularies').count().get();
    final activeToday = await firestore
        .collection('users')
        .where('lastStudyDate', isGreaterThanOrEqualTo: startToday)
        .count()
        .get();

    return AdminOverview(
      totalUsers: usersCount.count ?? 0,
      totalVocabularies: vocabCount.count ?? 0,
      activeToday: activeToday.count ?? 0,
    );
  }
}
