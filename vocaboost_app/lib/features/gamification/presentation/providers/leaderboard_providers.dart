import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../profile/domain/user_profile.dart';
import '../../data/leaderboard_repository.dart';
import '../../domain/leaderboard_board_builder.dart';

/// Repository leaderboard (mặc định Firestore, chỉ đọc collection công khai).
final leaderboardRepositoryProvider = Provider<LeaderboardRepository>(
  (ref) => FirestoreLeaderboardRepository(ref.watch(firestoreProvider)),
);

/// Trạng thái tổng hợp cho màn Xếp hạng.
class LeaderboardData {
  const LeaderboardData({required this.board, this.hasError = false});

  final LeaderboardBoard board;

  /// true khi đọc leaderboard thất bại (UI hiển thị error + Thử lại).
  final bool hasError;

  static const empty = LeaderboardData(board: LeaderboardBoard(rows: []));

  static LeaderboardData error() => const LeaderboardData(
        board: LeaderboardBoard(rows: []),
        hasError: true,
      );
}

/// Dữ liệu màn Xếp hạng (L08).
///
/// - Chỉ đọc repository ĐÚNG MỘT lần mỗi lần mở/làm mới màn: KHÔNG watch
///   currentUserProfileProvider (StreamProvider sẽ phát lại nhiều lần), chỉ lấy
///   các trường cần (uid, displayName, weeklyXP, weeklyXPResetAt) từ giá trị
///   đầu tiên đã có của hồ sơ.
/// - Bắt MỌI lỗi: trả LeaderboardData.error() thay vì ném (tránh retry timer
///   của Riverpod và luôn cho UI hiện nút Thử lại).
final leaderboardProvider = FutureProvider.autoDispose<LeaderboardData>((ref) async {
  final uid = ref.watch(authStateProvider.select((a) => a.value));
  final resolvedUid = uid ?? await _awaitFirstAuthValue(ref);
  if (resolvedUid == null) return LeaderboardData.empty;

  final repo = ref.read(leaderboardRepositoryProvider);

  try {
    final profile = await _awaitFirstProfileValue(ref, resolvedUid);
    final entries = await repo.fetchTop20();

    final now = ref.read(nowProvider)().toUtc();
    final board = const LeaderboardBoardBuilder().build(
      entries: entries,
      now: now,
      myUid: resolvedUid,
      myWeeklyXP: profile?.weeklyXP ?? 0,
      myWeeklyXPResetAt: profile?.weeklyXPResetAt,
      myDisplayName: profile?.displayName,
      myPhotoUrl: profile?.photoUrl,
    );
    return LeaderboardData(board: board);
  } catch (_) {
    return LeaderboardData.error();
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

/// Lấy hồ sơ của [uid] từ giá trị ĐẦU TIÊN đã có của currentUserProfileProvider.
/// Trả null nếu chưa có hồ sơ hợp lệ (loading lỗi, sai uid) — UI sẽ fallback.
Future<UserProfile?> _awaitFirstProfileValue(Ref ref, String uid) async {
  UserProfile? valueOf(AsyncValue<UserProfile?> async) =>
      (async.hasValue && async.value?.uid == uid) ? async.value : null;

  var async = ref.read(currentUserProfileProvider);
  if (async.hasValue) return valueOf(async);

  final completer = Completer<UserProfile?>();
  final subscription = ref.listen(currentUserProfileProvider, (previous, next) {
    if (completer.isCompleted) return;
    if (next.hasValue) {
      completer.complete(valueOf(next));
    } else if (next.hasError) {
      completer.complete(null);
    }
  });
  async = ref.read(currentUserProfileProvider);
  if (async.hasValue && !completer.isCompleted) {
    completer.complete(valueOf(async));
  }
  try {
    return await completer.future;
  } finally {
    subscription.close();
  }
}
