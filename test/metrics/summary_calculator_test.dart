import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/metrics/calculators/summary_calculator.dart';

ActivityRecord _record(
  DateTime startedAt, {
  Duration duration = const Duration(minutes: 30),
  double distanceMeters = 5000,
  double calories = 300,
}) {
  return ActivityRecord(
    id: 'a${startedAt.microsecondsSinceEpoch}',
    userId: 'u1',
    type: ActivityType.run,
    startedAt: startedAt,
    duration: duration,
    distanceMeters: distanceMeters,
    avgSpeedKmh: 10,
    calories: calories,
    createdAt: startedAt,
  );
}

DateTime _at(int year, int month, int day, [int hour = 9, int minute = 0]) =>
    DateTime(year, month, day, hour, minute);

void main() {
  final reference = DateTime(2026, 8, 13);

  group('calculateActivitySummary', () {
    test('aralık filtreler ve uç günleri dahil eder', () {
      final records = [
        _record(_at(2026, 8, 6)), // dışarıda
        _record(_at(2026, 8, 7)), // içeride (from)
        _record(_at(2026, 8, 13)), // içeride (to)
        _record(_at(2026, 8, 14)), // dışarıda
      ];
      final summary = calculateActivitySummary(
        records,
        from: _at(2026, 8, 7),
        to: _at(2026, 8, 13),
      );
      expect(summary.activityCount, 2);
      expect(summary.activeDayCount, 2);
      expect(summary.totalDistanceMeters, 10000);
      expect(summary.totalDuration, const Duration(minutes: 60));
      expect(summary.totalCalories, 600);
    });

    test('uç günün geç saatindeki kayıt dahil edilir (gün-normalize)', () {
      final records = [_record(_at(2026, 8, 13, 23, 59))];
      final summary = calculateActivitySummary(
        records,
        from: _at(2026, 8, 13),
        to: _at(2026, 8, 13),
      );
      expect(summary.activityCount, 1);
    });

    test('aynı gün birden çok kayıt günlük toplamda birleşir', () {
      final records = [
        _record(_at(2026, 8, 13, 7), distanceMeters: 5000),
        _record(_at(2026, 8, 13, 18), distanceMeters: 5000),
      ];
      final summary = calculateActivitySummary(
        records,
        from: _at(2026, 8, 1),
        to: _at(2026, 8, 31),
      );
      expect(summary.activityCount, 2);
      expect(summary.activeDayCount, 1);
      expect(summary.totalDistanceMeters, 10000);
      final day = summary.perDay['2026-08-13']!;
      expect(day.activityCount, 2);
      expect(day.distanceMeters, 10000);
      expect(day.duration, const Duration(minutes: 60));
      expect(day.calories, 600);
    });

    test('boş liste sıfır özet üretir', () {
      final summary = calculateActivitySummary(const []);
      expect(summary.activityCount, 0);
      expect(summary.activeDayCount, 0);
      expect(summary.totalDistanceMeters, 0);
      expect(summary.totalDuration, Duration.zero);
      expect(summary.totalCalories, 0);
      expect(summary.perDay, isEmpty);
    });
  });

  group('calculateWeeklySummary', () {
    test('referans dahil son 7 günü toplar (7 gün)', () {
      final records = [
        for (var i = 0; i < 7; i++) _record(_at(2026, 8, 13 - i)),
      ];
      final summary = calculateWeeklySummary(records, referenceDate: reference);
      expect(summary.from, DateTime(2026, 8, 7));
      expect(summary.to, DateTime(2026, 8, 13));
      expect(summary.activityCount, 7);
      expect(summary.activeDayCount, 7);
      expect(summary.totalDistanceMeters, 35000);
      expect(summary.totalDuration, const Duration(minutes: 210));
      expect(summary.totalCalories, 2100);
    });

    test('pencerenin dışındaki kayıtları hariç tutar', () {
      final records = [
        _record(_at(2026, 8, 6)), // 8 gün önce → dışarıda
        _record(_at(2026, 8, 13)),
      ];
      final summary = calculateWeeklySummary(records, referenceDate: reference);
      expect(summary.activityCount, 1);
    });
  });

  group('calculateMonthlySummary', () {
    test('takvim ayı sınırları içindeki kayıtları toplar', () {
      final records = [
        _record(_at(2026, 7, 31)), // önceki ay → dışarıda
        _record(_at(2026, 8, 1)), // dahil
        _record(_at(2026, 8, 13)), // dahil
        _record(_at(2026, 8, 31)), // ay sonu → dahil
        _record(_at(2026, 9, 1)), // sonraki ay → dışarıda
      ];
      final summary = calculateMonthlySummary(
        records,
        referenceDate: reference,
      );
      expect(summary.from, DateTime(2026, 8, 1));
      expect(summary.to, DateTime(2026, 8, 31));
      expect(summary.activityCount, 3);
      expect(summary.activeDayCount, 3);
    });

    test('farklı aydaki referans için o ay kullanılır', () {
      final records = [_record(_at(2026, 3, 5)), _record(_at(2026, 4, 1))];
      final summary = calculateMonthlySummary(
        records,
        referenceDate: DateTime(2026, 4, 15),
      );
      expect(summary.from, DateTime(2026, 4, 1));
      expect(summary.to, DateTime(2026, 4, 30));
      expect(summary.activityCount, 1);
    });
  });
}
