import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/core/utils/date_utils.dart';

void main() {
  group('nextMondayStartUtc', () {
    // 2026-11-16 (VN) là thứ Hai; thứ Hai kế tiếp là 2026-11-23.
    test('thứ Hai 00:00 VN -> thứ Hai tuần sau', () {
      final monday = DateTime.utc(2026, 11, 15, 17); // = 2026-11-16 00:00 VN
      expect(nextMondayStartUtc(monday), DateTime.utc(2026, 11, 22, 17));
    });

    test('thứ Ba -> thứ Hai tuần sau', () {
      final tuesday = DateTime.utc(2026, 11, 16, 17); // = 2026-11-17 00:00 VN
      expect(nextMondayStartUtc(tuesday), DateTime.utc(2026, 11, 22, 17));
    });

    test('thứ Bảy -> thứ Hai kế tiếp', () {
      final saturday = DateTime.utc(2026, 11, 21, 2); // = 2026-11-21 09:00 VN
      expect(nextMondayStartUtc(saturday), DateTime.utc(2026, 11, 22, 17));
    });

    test('Chủ nhật -> thứ Hai kế tiếp', () {
      final sunday = DateTime.utc(2026, 11, 21, 20); // = 2026-11-22 03:00 VN
      expect(nextMondayStartUtc(sunday), DateTime.utc(2026, 11, 22, 17));
    });

    test('kết quả luôn là UTC', () {
      final result = nextMondayStartUtc(DateTime.now());
      expect(result.isUtc, isTrue);
      expect(result.minute, 0);
      expect(result.second, 0);
    });
  });
}
