import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/date_utils.dart';

void main() {
  group('startOfVietnamDayUtc', () {
    test('trả UTC 00:00 UTC+7 của ngày chứa dateTime', () {
      // 2026-11-27 16:59:59Z = 2026-11-27 23:59:59 VN
      //   → 00:00 VN ngày 27 = 2026-11-26 17:00Z.
      expect(
        startOfVietnamDayUtc(DateTime.utc(2026, 11, 27, 16, 59, 59)),
        DateTime.utc(2026, 11, 26, 17),
      );
      // 2026-11-27 17:00:00Z = 2026-11-28 00:00:00 VN
      //   → 00:00 VN ngày 28 = 2026-11-27 17:00Z.
      expect(
        startOfVietnamDayUtc(DateTime.utc(2026, 11, 27, 17, 0, 0)),
        DateTime.utc(2026, 11, 27, 17),
      );
    });

    test('kết quả luôn là UTC', () {
      expect(startOfVietnamDayUtc(DateTime.now()).isUtc, isTrue);
    });
  });

  group('vietnamDayDifference', () {
    test('cùng ngày lịch UTC+7 → 0', () {
      expect(
        vietnamDayDifference(
          DateTime.utc(2026, 11, 27, 5), // 12:00 VN
          DateTime.utc(2026, 11, 27, 16), // 23:00 VN
        ),
        0,
      );
    });

    test('liên tiếp → ±1', () {
      expect(
        vietnamDayDifference(
          DateTime.utc(2026, 11, 27, 17), // 00:00 VN ngày 28
          DateTime.utc(2026, 11, 26, 17), // 00:00 VN ngày 27
        ),
        1,
      );
      expect(
        vietnamDayDifference(
          DateTime.utc(2026, 11, 26, 17),
          DateTime.utc(2026, 11, 27, 17),
        ),
        -1,
      );
    });

    test('cách 2 ngày → 2', () {
      expect(
        vietnamDayDifference(
          DateTime.utc(2026, 11, 28, 17), // 00:00 VN ngày 29
          DateTime.utc(2026, 11, 26, 17), // 00:00 VN ngày 27
        ),
        2,
      );
    });

    test('16:59:59Z và 17:00:00Z thuộc hai ngày lịch khác nhau', () {
      final before = startOfVietnamDayUtc(
        DateTime.utc(2026, 11, 27, 16, 59, 59),
      );
      final after = startOfVietnamDayUtc(
        DateTime.utc(2026, 11, 27, 17, 0, 0),
      );
      expect(vietnamDayDifference(after, before), 1);
      expect(before == after, isFalse);
    });
  });
}
