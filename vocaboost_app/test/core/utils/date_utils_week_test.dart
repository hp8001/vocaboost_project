import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/date_utils.dart';

void main() {
  group('startOfVietnamWeekUtc', () {
    test('thứ Hai 00:00 UTC+7 → chính nó (2026-11-09 00:00 VN = 08/11 17:00Z)',
        () {
      final now = DateTime.utc(2026, 11, 8, 17, 0);
      expect(startOfVietnamWeekUtc(now), DateTime.utc(2026, 11, 8, 17, 0));
    });

    test('Chủ nhật 23:59 UTC+7 vẫn thuộc tuần đó (15/11 23:59 VN = 15/11 16:59Z)',
        () {
      final now = DateTime.utc(2026, 11, 15, 16, 59);
      expect(startOfVietnamWeekUtc(now), DateTime.utc(2026, 11, 8, 17, 0));
    });

    test('thứ Hai 00:01 UTC+7 → tuần mới (16/11 00:01 VN = 15/11 17:01Z)', () {
      final now = DateTime.utc(2026, 11, 15, 17, 1);
      expect(startOfVietnamWeekUtc(now), DateTime.utc(2026, 11, 15, 17, 0));
    });

    test('qua năm: thứ Năm 31/12/2026 thuộc tuần 28/12/2026 – 03/01/2027', () {
      final now = DateTime.utc(2026, 12, 31, 8, 0); // 15:00 VN
      expect(startOfVietnamWeekUtc(now), DateTime.utc(2026, 12, 27, 17, 0));
    });
  });

  group('formatVietnamWeekLabel', () {
    test('nhãn Tuần dd/MM – dd/MM (09/11 – 15/11/2026)', () {
      final now = DateTime.utc(2026, 11, 13, 0, 55); // thứ Sáu 07:55 VN
      expect(formatVietnamWeekLabel(now), 'Tuần 09/11 – 15/11');
    });

    test('qua năm: 28/12/2026 – 03/01/2027', () {
      final now = DateTime.utc(2026, 12, 31, 8, 0);
      expect(formatVietnamWeekLabel(now), 'Tuần 28/12 – 03/01');
    });

    test('biên thứ Hai 00:00 UTC+7 bắt đầu tuần mới', () {
      final now = DateTime.utc(2026, 11, 8, 17, 0); // 09/11 00:00 VN
      expect(formatVietnamWeekLabel(now), 'Tuần 09/11 – 15/11');
    });
  });
}
