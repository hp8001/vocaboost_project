import 'leaderboard_entry.dart';

/// Một hàng trên bảng xếp hạng.
class LeaderboardRow {
  const LeaderboardRow({required this.entry, this.rank, this.isMe = false});

  final LeaderboardEntry entry;

  /// Số hạng kiểu thi đấu (1, 2, 2, 4…). Null với hàng riêng của mình khi
  /// ngoài top 20 (không có hạng).
  final int? rank;

  /// true khi hàng thuộc về người dùng hiện tại.
  final bool isMe;
}

/// Kết quả dựng bảng xếp hạng.
class LeaderboardBoard {
  const LeaderboardBoard({required this.rows, this.outsideRow});

  /// Các hàng top (đã lọc tuần hiện tại, sắp xếp, kèm hạng).
  final List<LeaderboardRow> rows;

  /// Hàng riêng của mình khi không nằm trong top 20; null khi mình đã có trong
  /// [rows] hoặc khi không cần hiển thị (vd. danh sách rỗng).
  final LeaderboardRow? outsideRow;

  bool get isEmpty => rows.isEmpty;
}

/// Dựng bảng xếp hạng từ các bản ghi `leaderboard` + hồ sơ của chính mình.
///
/// Quy tắc (plan v33 > xp_gamification.leaderboard):
/// - Bỏ bản ghi tuần cũ (weeklyXPResetAt <= now).
/// - Sắp giảm dần theo weeklyXP; hòa thì theo displayName rồi uid (ổn định).
/// - Hạng kiểu thi đấu: cùng điểm thì cùng hạng (1, 2, 2, 4…).
/// - Hàng của mình (uid trùng) được đánh dấu isMe.
/// - Nếu mình KHÔNG có trong top: tạo hàng riêng "Bạn" lấy điểm từ hồ sơ
///   users của chính mình (0 nếu weeklyXPResetAt của hồ sơ <= now hoặc null),
///   không có số hạng.
class LeaderboardBoardBuilder {
  const LeaderboardBoardBuilder();

  LeaderboardBoard build({
    required List<LeaderboardEntry> entries,
    required DateTime now,
    String? myUid,
    int myWeeklyXP = 0,
    DateTime? myWeeklyXPResetAt,
    String? myDisplayName,
    String? myPhotoUrl,
  }) {
    final utcNow = now.toUtc();

    // 1. Lọc tuần cũ: chỉ giữ bản ghi còn hiệu lực (weeklyXPResetAt > now).
    final valid = <LeaderboardEntry>[
      for (final e in entries)
        if (e.weeklyXPResetAt.isAfter(utcNow)) e,
    ];

    int compare(LeaderboardEntry a, LeaderboardEntry b) {
      final byXp = b.weeklyXP.compareTo(a.weeklyXP);
      if (byXp != 0) return byXp;
      final byName = a.displayName.compareTo(b.displayName);
      if (byName != 0) return byName;
      return a.uid.compareTo(b.uid);
    }

    // 2. Sắp xếp rồi dedupe theo uid (giữ bản ghi có weeklyXP cao hơn).
    final sorted = [...valid]..sort(compare);
    final bestByUid = <String, LeaderboardEntry>{};
    for (final e in sorted) {
      final existing = bestByUid[e.uid];
      if (existing == null || e.weeklyXP > existing.weeklyXP) {
        bestByUid[e.uid] = e;
      }
    }
    final deduped = bestByUid.values.toList()..sort(compare);

    // 3. Gán hạng thi đấu: cùng điểm với người trước thì cùng hạng.
    final rows = <LeaderboardRow>[];
    var previousRank = 0;
    int? previousXp;
    for (var i = 0; i < deduped.length; i++) {
      final e = deduped[i];
      final rank = (previousXp != null && e.weeklyXP == previousXp)
          ? previousRank
          : i + 1;
      rows.add(
        LeaderboardRow(entry: e, rank: rank, isMe: e.uid == myUid),
      );
      previousRank = rank;
      previousXp = e.weeklyXP;
    }

    // Danh sách rỗng (sau lọc): chỉ empty, KHÔNG hàng riêng.
    if (rows.isEmpty) return const LeaderboardBoard(rows: []);

    // 4. Hàng riêng khi mình không nằm trong top.
    LeaderboardRow? outsideRow;
    if (myUid != null && !rows.any((r) => r.entry.uid == myUid)) {
      final resetAt = myWeeklyXPResetAt;
      final xp = (resetAt != null && resetAt.isAfter(utcNow)) ? myWeeklyXP : 0;
      outsideRow = LeaderboardRow(
        entry: LeaderboardEntry(
          uid: myUid,
          displayName: myDisplayName ?? 'Bạn',
          photoUrl: myPhotoUrl,
          weeklyXP: xp,
          weeklyXPResetAt: utcNow,
        ),
        isMe: true,
      );
    }

    return LeaderboardBoard(rows: rows, outsideRow: outsideRow);
  }
}
