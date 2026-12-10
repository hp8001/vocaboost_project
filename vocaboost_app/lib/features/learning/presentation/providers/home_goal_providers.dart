import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../gamification/data/firestore_today_learned_reader.dart';
import '../../../statistics/domain/study_forecast.dart';
import '../../../statistics/presentation/providers/stats_providers.dart';
import 'home_providers.dart';

/// Kết quả đọc số từ đã học hôm nay (thẻ "Mục tiêu hôm nay").
///
/// Bắt MỌI lỗi theo mẫu HomeOverview/Stats (không ném — tránh retry-timer của
/// Riverpod) và mang cờ [hasError] để UI hiển thị inline error + Thử lại.
class HomeTodayLearned {
  const HomeTodayLearned({required this.value, required this.hasError});

  final int value;
  final bool hasError;

  static const error = HomeTodayLearned(value: 0, hasError: true);
}

/// Reader số từ đã học trong ngày (mặc định Firestore — cùng nguồn với thưởng
/// +20 XP của `FirestoreStudySessionSink` nên số trên Home khớp lúc nhận thưởng).
final todayLearnedReaderProvider = Provider<TodayLearnedReader>(
  (ref) => FirestoreTodayLearnedReader(ref.watch(firestoreProvider)),
);

/// Số từ đã học hôm nay (theo giờ Việt Nam UTC+7).
final homeTodayLearnedProvider = FutureProvider.autoDispose<HomeTodayLearned>(
  (ref) async {
    final uid = ref.watch(authStateProvider.select((a) => a.value));
    final resolvedUid = uid ?? await _awaitFirstAuthValue(ref);
    if (resolvedUid == null) {
      return const HomeTodayLearned(value: 0, hasError: false);
    }
    try {
      final now = ref.read(nowProvider)().toUtc();
      final value = await ref.read(todayLearnedReaderProvider).learnedToday(
            uid: resolvedUid,
            now: now,
          );
      return HomeTodayLearned(value: value, hasError: false);
    } catch (_) {
      return HomeTodayLearned.error;
    }
  },
);

/// Kết quả dự báo tiến độ (thẻ "Dự báo tiến độ" trên Home).
class HomeForecast {
  const HomeForecast({
    required this.forecast,
    required this.targetWords,
    required this.learnedWords,
    required this.hasError,
  });

  final StudyForecast forecast;
  final int targetWords;
  final int learnedWords;
  final bool hasError;

  static const empty = HomeForecast(
    forecast: NotEnoughData(),
    targetWords: 0,
    learnedWords: 0,
    hasError: false,
  );

  static const error = HomeForecast(
    forecast: NotEnoughData(),
    targetWords: 0,
    learnedWords: 0,
    hasError: true,
  );
}

/// Dự báo tiến độ cho Home.
///
/// - Tái sử dụng [homeOverviewProvider] để lấy targetWords/learnedWords (đúng
///   cùng định nghĩa với màn Thống kê) — không đọc lại progress/vocab/topics.
/// - Chỉ thêm MỘT lần đọc `fetchFirstSessionDate` rồi tính qua
///   [StudyForecastEngine] (không sửa engine).
/// - Bắt MỌI lỗi: trả [HomeForecast.error] thay vì ném.
final homeForecastProvider = FutureProvider.autoDispose<HomeForecast>((ref) async {
  final uid = ref.watch(authStateProvider.select((a) => a.value));
  final resolvedUid = uid ?? await _awaitFirstAuthValue(ref);
  if (resolvedUid == null) return HomeForecast.empty;

  final overview = await ref.watch(homeOverviewProvider.future);
  if (overview.hasError) return HomeForecast.error;

  try {
    final firstStudyDate =
        await ref.read(studySessionReaderProvider).fetchFirstSessionDate(uid: resolvedUid);
    final now = ref.read(nowProvider)().toUtc();
    final forecast = StudyForecastEngine.forecast(
      targetWords: overview.targetWords,
      learned: overview.learnedWords,
      firstStudyDate: firstStudyDate,
      now: now,
    );
    return HomeForecast(
      forecast: forecast,
      targetWords: overview.targetWords,
      learnedWords: overview.learnedWords,
      hasError: false,
    );
  } catch (_) {
    return HomeForecast.error;
  }
});

/// Chờ authStateProvider phát giá trị đầu tiên (trạng thái loading).
/// Trả về uid (có thể null nếu người dùng chưa đăng nhập).
Future<String?> _awaitFirstAuthValue(Ref ref) async {
  var auth = ref.read(authStateProvider);
  if (auth.hasValue) return auth.value;
  final completer = Completer<String?>();
  final subscription = ref.listen(authStateProvider, (previous, next) {
    if (next.hasValue && !completer.isCompleted) completer.complete(next.value);
  });
  // Kiểm tra lại sau khi đã subscribe (tránh mất event giữa read và listen).
  auth = ref.read(authStateProvider);
  if (auth.hasValue && !completer.isCompleted) completer.complete(auth.value);
  try {
    return await completer.future;
  } finally {
    subscription.close();
  }
}
