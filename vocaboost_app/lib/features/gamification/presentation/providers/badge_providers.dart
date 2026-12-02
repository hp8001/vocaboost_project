import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/firestore_badge_master_repository.dart';
import '../../data/user_badge_shelf_repository.dart';
import '../../domain/badge_definition.dart';
import '../../domain/badge_shelf_builder.dart';
import '../../domain/user_badge.dart';

/// Repository định nghĩa huy hiệu (mặc định Firestore, chỉ đọc).
final badgeMasterRepositoryProvider = Provider<BadgeMasterRepository>(
  (ref) => FirestoreBadgeMasterRepository(ref.watch(firestoreProvider)),
);

/// Repository huy hiệu người dùng (mặc định Firestore).
final userBadgeShelfRepositoryProvider = Provider<UserBadgeShelfRepository>(
  (ref) => FirestoreUserBadgeShelfRepository(ref.watch(firestoreProvider)),
);

/// Trạng thái tổng hợp cho màn Huy hiệu.
class BadgeShelfData {
  const BadgeShelfData({
    required this.items,
    required this.earned,
    required this.total,
    required this.pending,
    this.hasError = false,
  });

  /// Lưới ô (đã sắp xếp).
  final List<BadgeShelfItem> items;

  /// Số huy hiệu đã đạt (chỉ tính trong master).
  final int earned;

  /// Tổng số huy hiệu trong master.
  final int total;

  /// Các huy hiệu chưa thông báo (theo thứ tự hàm thuần).
  final List<BadgeDefinition> pending;

  final bool hasError;

  static const empty = BadgeShelfData(
    items: [],
    earned: 0,
    total: 0,
    pending: [],
  );

  static BadgeShelfData error() => const BadgeShelfData(
        items: [],
        earned: 0,
        total: 0,
        pending: [],
        hasError: true,
      );
}

const _builder = BadgeShelfBuilder();

/// Dữ liệu màn Huy hiệu (L09): đọc master + huy hiệu người dùng đúng MỘT lần
/// mỗi lần mở/làm mới. Bắt MỌI lỗi → [BadgeShelfData.error] (tránh retry
/// timer của Riverpod) — giống homeOverviewProvider/leaderboardProvider.
final badgeShelfProvider =
    FutureProvider.autoDispose<BadgeShelfData>((ref) async {
  final uid = ref.watch(authStateProvider.select((a) => a.value));
  final resolvedUid = uid ?? await _awaitFirstAuthValue(ref);
  if (resolvedUid == null) return BadgeShelfData.empty;

  try {
    final masterRepo = ref.read(badgeMasterRepositoryProvider);
    final shelfRepo = ref.read(userBadgeShelfRepositoryProvider);

    final results = await Future.wait<Object>([
      masterRepo.fetchAll(),
      shelfRepo.fetchAll(resolvedUid),
    ]);
    final master = results[0] as List<BadgeDefinition>;
    final userBadges = results[1] as List<UserBadge>;

    final items = _builder.build(master: master, userBadges: userBadges);
    final pending =
        _builder.pendingNotifications(master: master, userBadges: userBadges);
    final earned = items.where((item) => item.earned).length;

    return BadgeShelfData(
      items: items,
      earned: earned,
      total: master.length,
      pending: pending,
    );
  } catch (_) {
    return BadgeShelfData.error();
  }
});

/// Chờ authStateProvider phát giá trị đầu tiên (trạng thái loading).
Future<String?> _awaitFirstAuthValue(Ref ref) async {
  var auth = ref.read(authStateProvider);
  if (auth.hasValue) return auth.value;
  final completer = Completer<String?>();
  final subscription = ref.listen(authStateProvider, (previous, next) {
    if (next.hasValue && !completer.isCompleted) completer.complete(next.value);
  });
  auth = ref.read(authStateProvider);
  if (auth.hasValue && !completer.isCompleted) completer.complete(auth.value);
  try {
    return await completer.future;
  } finally {
    subscription.close();
  }
}
