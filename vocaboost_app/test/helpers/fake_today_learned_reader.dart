import 'package:vocaboost_app/features/gamification/data/firestore_today_learned_reader.dart';

/// Fake [TodayLearnedReader] cho test Home (P10-3b).
class FakeTodayLearnedReader implements TodayLearnedReader {
  FakeTodayLearnedReader({this.learned = 0, this.errorToThrow});

  int learned;
  Object? errorToThrow;

  int learnedTodayCalls = 0;
  String? lastUid;
  DateTime? lastNow;

  @override
  Future<int> learnedToday({required String uid, required DateTime now}) async {
    learnedTodayCalls++;
    lastUid = uid;
    lastNow = now;
    final e = errorToThrow;
    if (e != null) throw e;
    return learned;
  }
}
