import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/date_utils.dart';

void main() {
  group('formatVietnamDate', () {
    test('biên UTC 16:59:59 vs 17:00:00 khác ngày VN', () {
      expect(
        formatVietnamDate(DateTime.utc(2026, 11, 20, 16, 59, 59)),
        '20/11/2026',
      );
      expect(
        formatVietnamDate(DateTime.utc(2026, 11, 20, 17, 0, 0)),
        '21/11/2026',
      );
    });

    test('pad số 0', () {
      expect(
        formatVietnamDate(DateTime.utc(2026, 1, 5, 20, 0)),
        '06/01/2026',
      );
    });

    test('đầu vào local (không UTC) cùng instant cho cùng kết quả', () {
      final utc = DateTime.utc(2026, 11, 20, 17, 0);
      final local = DateTime.fromMillisecondsSinceEpoch(
        utc.millisecondsSinceEpoch,
        isUtc: false,
      );
      expect(formatVietnamDate(local), formatVietnamDate(utc));
    });
  });
}
