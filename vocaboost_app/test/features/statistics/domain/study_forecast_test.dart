import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/date_utils.dart';
import 'package:vocaboost_app/features/statistics/domain/study_forecast.dart';

void main() {
  final now = DateTime.utc(2026, 11, 28, 8, 0); // 15:00 VN 28/11
  final today = startOfVietnamDayUtc(now);

  group('StudyForecastEngine.forecast', () {
    test('learned = 0 → NotEnoughData', () {
      final r = StudyForecastEngine.forecast(
        targetWords: 100,
        learned: 0,
        firstStudyDate: DateTime.utc(2026, 11, 1),
        now: now,
      );
      expect(r, isA<NotEnoughData>());
    });

    test('firstStudyDate null → NotEnoughData', () {
      final r = StudyForecastEngine.forecast(
        targetWords: 100,
        learned: 5,
        firstStudyDate: null,
        now: now,
      );
      expect(r, isA<NotEnoughData>());
    });

    test('remaining <= 0 → Completed', () {
      final r = StudyForecastEngine.forecast(
        targetWords: 10,
        learned: 12,
        firstStudyDate: DateTime.utc(2026, 11, 1),
        now: now,
      );
      expect(r, isA<Completed>());
    });

    test('targetWords = 0 mà đã học → Completed', () {
      final r = StudyForecastEngine.forecast(
        targetWords: 0,
        learned: 5,
        firstStudyDate: DateTime.utc(2026, 11, 1),
        now: now,
      );
      expect(r, isA<Completed>());
    });

    test('daysSinceStart = 1 khi firstStudyDate là hôm nay (cùng ngày VN)', () {
      final first = DateTime.utc(2026, 11, 28, 16, 59); // VN 23:59 28/11
      final r = StudyForecastEngine.forecast(
        targetWords: 10,
        learned: 2,
        firstStudyDate: first,
        now: now,
      ) as Estimate;
      expect(r.avgPerDay, closeTo(2.0, 1e-9)); // 2 / 1
      expect(r.remainingWords, 8);
      expect(r.daysRemaining, (8 * 1 + 2 - 1) ~/ 2); // 4
      expect(r.isFarFuture, isFalse);
    });

    test('daysSinceStart = 2 khi firstStudyDate là hôm qua (khác ngày VN)', () {
      final first = DateTime.utc(2026, 11, 27, 8, 0); // VN 15:00 27/11
      expect(vietnamDayDifference(today, startOfVietnamDayUtc(first)), 1);
      final r = StudyForecastEngine.forecast(
        targetWords: 10,
        learned: 2,
        firstStudyDate: first,
        now: now,
      ) as Estimate;
      expect(r.avgPerDay, closeTo(1.0, 1e-9)); // 2 / 2
      expect(r.remainingWords, 8);
      expect(r.daysRemaining, (8 * 2 + 2 - 1) ~/ 2); // 8
    });

    test('(learned=3, days=11, remaining=15) → daysRemaining = 55 (không dùng ceil float)', () {
      final first = today.subtract(const Duration(days: 10));
      final r = StudyForecastEngine.forecast(
        targetWords: 18,
        learned: 3,
        firstStudyDate: first,
        now: now,
      ) as Estimate;
      expect(r.remainingWords, 15);
      expect(r.daysRemaining, 55);
      expect(r.avgPerDay, closeTo(3 / 11, 1e-9));
    });

    test('(learned=3, days=11, remaining=27) → daysRemaining = 99', () {
      final first = today.subtract(const Duration(days: 10));
      final r = StudyForecastEngine.forecast(
        targetWords: 30,
        learned: 3,
        firstStudyDate: first,
        now: now,
      ) as Estimate;
      expect(r.remainingWords, 27);
      expect(r.daysRemaining, 99);
    });

    test('estimatedDate = hôm nay + daysRemaining ngày (đầu ngày UTC+7)', () {
      final first = today.subtract(const Duration(days: 10));
      final r = StudyForecastEngine.forecast(
        targetWords: 18,
        learned: 3,
        firstStudyDate: first,
        now: now,
      ) as Estimate;
      final expected = today.add(const Duration(days: 55));
      expect(r.estimatedDate, expected);
      expect(r.estimatedDate, startOfVietnamDayUtc(expected));
    });

    test('isFarFuture false khi daysRemaining ≤ 365 (biên chính xác 365)', () {
      final r = StudyForecastEngine.forecast(
        targetWords: 366,
        learned: 1,
        firstStudyDate: now,
        now: now,
      ) as Estimate;
      expect(r.daysRemaining, 365);
      expect(r.isFarFuture, isFalse);
    });

    test('isFarFuture true khi daysRemaining > 365', () {
      final r = StudyForecastEngine.forecast(
        targetWords: 1000,
        learned: 1,
        firstStudyDate: now,
        now: now,
      ) as Estimate;
      expect(r.daysRemaining, 999);
      expect(r.isFarFuture, isTrue);
    });

    test('firstStudyDate trong tương lai → daysSinceStart kẹp tối thiểu 1', () {
      final r = StudyForecastEngine.forecast(
        targetWords: 10,
        learned: 2,
        firstStudyDate: DateTime.utc(2026, 12, 1),
        now: now,
      ) as Estimate;
      expect(r.avgPerDay, closeTo(2.0, 1e-9));
      expect(r.remainingWords, 8);
      expect(r.daysRemaining, (8 * 1 + 2 - 1) ~/ 2);
    });
  });
}
