import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';

void main() {
  group('ensureAvailable', () {
    test('rỗng + fromCache=true → ném OfflineDataUnavailableException', () {
      expect(
        () => ensureAvailable(isEmpty: true, fromCache: true),
        throwsA(isA<OfflineDataUnavailableException>()),
      );
    });

    test('rỗng + fromCache=false (rỗng thật từ server) → không ném', () {
      expect(
        () => ensureAvailable(isEmpty: true, fromCache: false),
        returnsNormally,
      );
    });

    test('không rỗng + fromCache=true (có dữ liệu offline) → không ném', () {
      expect(
        () => ensureAvailable(isEmpty: false, fromCache: true),
        returnsNormally,
      );
    });

    test('không rỗng + fromCache=false → không ném', () {
      expect(
        () => ensureAvailable(isEmpty: false, fromCache: false),
        returnsNormally,
      );
    });
  });

  group('shouldPrefetch', () {
    final now = DateTime.utc(2026, 11, 19, 10, 0);
    const interval = Duration(hours: 24);

    test('chưa có mốc → true', () {
      expect(shouldPrefetch(null, now, interval), isTrue);
    });

    test('trong 24h → false', () {
      expect(
        shouldPrefetch(now.subtract(const Duration(hours: 23)), now, interval),
        isFalse,
      );
    });

    test('đúng 24h → true (>=)', () {
      expect(
        shouldPrefetch(now.subtract(const Duration(hours: 24)), now, interval),
        isTrue,
      );
    });

    test('quá 24h → true', () {
      expect(
        shouldPrefetch(now.subtract(const Duration(hours: 25)), now, interval),
        isTrue,
      );
    });

    test('chuẩn hóa UTC khi input kèm offset', () {
      // 2026-11-18T17:00:00+07:00 = 10:00 UTC (cùng now).
      final withOffset = DateTime.parse('2026-11-18T17:00:00+07:00');
      expect(shouldPrefetch(withOffset, now, interval), isTrue);
    });
  });

  group('isOfflineErrorCode', () {
    test('unavailable → true', () {
      expect(isOfflineErrorCode('unavailable'), isTrue);
    });

    test('các mã khác → false', () {
      for (final code in ['not-found', 'permission-denied', '', 'unknown']) {
        expect(isOfflineErrorCode(code), isFalse, reason: code);
      }
    });
  });
}
