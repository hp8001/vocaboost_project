import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/gamification/domain/leaderboard_board_builder.dart';
import 'package:vocaboost_app/features/gamification/domain/leaderboard_entry.dart';

LeaderboardEntry _entry(
  String uid, {
  required int xp,
  required DateTime resetAt,
  String name = '',
}) =>
    LeaderboardEntry(
      uid: uid,
      displayName: name.isEmpty ? 'Người $uid' : name,
      weeklyXP: xp,
      weeklyXPResetAt: resetAt,
    );

void main() {
  // Thứ Sáu 15:00 VN — tuần hiện tại: 16/11 (00:00 VN) → 22/11/2026.
  final now = DateTime.utc(2026, 11, 20, 8, 0);
  // Đầu tuần kế tiếp = 23/11 00:00 VN → resetAt của bản ghi hợp lệ.
  final nextReset = DateTime.utc(2026, 11, 22, 17, 0);
  // Đầu tuần trước = 16/11 00:00 VN → bản ghi tuần cũ.
  final oldReset = DateTime.utc(2026, 11, 15, 17, 0);

  const builder = LeaderboardBoardBuilder();

  group('LeaderboardBoardBuilder', () {
    test('bỏ bản ghi tuần cũ (weeklyXPResetAt <= now)', () {
      final board = builder.build(
        entries: [
          _entry('a', xp: 100, resetAt: nextReset),
          _entry('b', xp: 200, resetAt: oldReset),
        ],
        now: now,
        myUid: 'me',
      );
      expect(board.rows.length, 1);
      expect(board.rows.first.entry.uid, 'a');
    });

    test('sắp xếp giảm dần theo weeklyXP', () {
      final board = builder.build(
        entries: [
          _entry('a', xp: 100, resetAt: nextReset),
          _entry('b', xp: 300, resetAt: nextReset),
          _entry('c', xp: 200, resetAt: nextReset),
        ],
        now: now,
        myUid: 'z',
      );
      expect(
        board.rows.map((r) => r.entry.weeklyXP).toList(),
        [300, 200, 100],
      );
    });

    test('hòa điểm → cùng hạng kiểu thi đấu (1, 2, 2, 4)', () {
      final board = builder.build(
        entries: [
          _entry('a', xp: 100, resetAt: nextReset),
          _entry('b', xp: 90, resetAt: nextReset),
          _entry('c', xp: 90, resetAt: nextReset),
          _entry('d', xp: 80, resetAt: nextReset),
        ],
        now: now,
        myUid: 'z',
      );
      expect(board.rows.map((r) => r.rank).toList(), [1, 2, 2, 4]);
    });

    test('hòa điểm → sắp theo displayName rồi uid (ổn định)', () {
      final board = builder.build(
        entries: [
          _entry('b', xp: 90, resetAt: nextReset, name: 'An'),
          _entry('a', xp: 90, resetAt: nextReset, name: 'Bình'),
          _entry('c', xp: 90, resetAt: nextReset, name: 'An'),
        ],
        now: now,
        myUid: 'z',
      );
      expect(board.rows.map((r) => r.entry.uid).toList(), ['b', 'c', 'a']);
    });

    test('isMe khi uid trùng trong top; không hàng riêng', () {
      final board = builder.build(
        entries: [
          _entry('a', xp: 100, resetAt: nextReset),
          _entry('me', xp: 50, resetAt: nextReset),
        ],
        now: now,
        myUid: 'me',
      );
      expect(board.rows[0].isMe, isFalse);
      expect(board.rows[1].isMe, isTrue);
      expect(board.outsideRow, isNull);
    });

    test('mình ngoài top → hàng riêng không hạng, điểm từ hồ sơ', () {
      final board = builder.build(
        entries: [
          _entry('a', xp: 100, resetAt: nextReset),
        ],
        now: now,
        myUid: 'me',
        myWeeklyXP: 42,
        myWeeklyXPResetAt: nextReset,
        myDisplayName: 'Minh',
      );
      expect(board.outsideRow, isNotNull);
      expect(board.outsideRow!.rank, isNull);
      expect(board.outsideRow!.isMe, isTrue);
      expect(board.outsideRow!.entry.weeklyXP, 42);
    });

    test('mình ngoài top → hàng riêng nhận photoUrl từ hồ sơ', () {
      final board = builder.build(
        entries: [_entry('a', xp: 100, resetAt: nextReset)],
        now: now,
        myUid: 'me',
        myWeeklyXP: 42,
        myWeeklyXPResetAt: nextReset,
        myDisplayName: 'Minh',
        myPhotoUrl: 'https://example.com/a.png',
      );
      expect(board.outsideRow, isNotNull);
      expect(board.outsideRow!.entry.photoUrl, 'https://example.com/a.png');
    });

    test('resetAt hồ sơ cũ hoặc null → hàng riêng 0 XP', () {
      final entries = [_entry('a', xp: 100, resetAt: nextReset)];

      final stale = builder.build(
        entries: entries,
        now: now,
        myUid: 'me',
        myWeeklyXP: 99,
        myWeeklyXPResetAt: oldReset,
      );
      expect(stale.outsideRow!.entry.weeklyXP, 0);

      final none = builder.build(
        entries: entries,
        now: now,
        myUid: 'me',
        myWeeklyXP: 99,
        myWeeklyXPResetAt: null,
      );
      expect(none.outsideRow!.entry.weeklyXP, 0);
    });

    test('danh sách rỗng (sau lọc) → empty, không hàng riêng', () {
      final board = builder.build(
        entries: const [],
        now: now,
        myUid: 'me',
        myWeeklyXP: 100,
        myWeeklyXPResetAt: nextReset,
      );
      expect(board.isEmpty, isTrue);
      expect(board.outsideRow, isNull);

      final allOld = builder.build(
        entries: [_entry('a', xp: 100, resetAt: oldReset)],
        now: now,
        myUid: 'me',
        myWeeklyXP: 100,
        myWeeklyXPResetAt: nextReset,
      );
      expect(allOld.isEmpty, isTrue);
      expect(allOld.outsideRow, isNull);
    });

    test('trùng uid → giữ bản ghi có weeklyXP cao hơn', () {
      final board = builder.build(
        entries: [
          _entry('a', xp: 100, resetAt: nextReset),
          _entry('a', xp: 120, resetAt: nextReset),
        ],
        now: now,
        myUid: 'z',
      );
      expect(board.rows.length, 1);
      expect(board.rows.single.entry.weeklyXP, 120);
    });

    test('myUid null → không có hàng riêng', () {
      final board = builder.build(
        entries: [_entry('a', xp: 100, resetAt: nextReset)],
        now: now,
      );
      expect(board.outsideRow, isNull);
    });
  });
}
