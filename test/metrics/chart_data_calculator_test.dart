import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/metrics/calculators/chart_data_calculator.dart';
import 'package:ritma/metrics/calculators/summary_calculator.dart';

ActivityRecord _record(String id, DateTime startedAt, {double meters = 5000}) {
  return ActivityRecord(
    id: id,
    userId: 'u1',
    type: ActivityType.run,
    startedAt: startedAt,
    duration: const Duration(minutes: 30),
    distanceMeters: meters,
    avgSpeedKmh: 10,
    calories: 300,
    createdAt: startedAt,
  );
}

void main() {
  final reference = DateTime(2026, 8, 13, 12, 0);

  test('haftalık seri 7 gün üretir ve boş günleri 0 ile doldurur', () {
    final records = [
      _record('t1', DateTime(2026, 8, 13, 7, 0), meters: 5000),
      _record('t2', DateTime(2026, 8, 10, 7, 0), meters: 3000),
    ];
    final summary = calculateWeeklySummary(records, referenceDate: reference);
    final series = buildDaySeries(summary);

    expect(series, hasLength(7));
    expect(series.first.date, DateTime(2026, 8, 7));
    expect(series.last.date, DateTime(2026, 8, 13));

    // 13 Ağu (index 6) → 5 km; 10 Ağu (index 3) → 3 km.
    expect(series[6].distanceMeters, closeTo(5000, 0.01));
    expect(series[3].distanceMeters, closeTo(3000, 0.01));
    expect(series[0].distanceMeters, 0);
    expect(series[5].distanceMeters, 0);

    // Süre de gün bazında toplanır.
    expect(series[6].duration, const Duration(minutes: 30));
  });

  test('aylık seri ayın tamamını kapsar', () {
    final records = [
      _record('m1', DateTime(2026, 8, 1, 7, 0)),
      _record('m2', DateTime(2026, 8, 31, 7, 0)),
    ];
    final summary = calculateMonthlySummary(records, referenceDate: reference);
    final series = buildDaySeries(summary);

    expect(series, hasLength(31));
    expect(series.first.date, DateTime(2026, 8, 1));
    expect(series.last.date, DateTime(2026, 8, 31));
    expect(series[0].distanceMeters, closeTo(5000, 0.01));
    expect(series[30].distanceMeters, closeTo(5000, 0.01));
    expect(series[15].distanceMeters, 0);
  });

  test('days parametresi seriyi sınırlar', () {
    final summary = calculateWeeklySummary(const [], referenceDate: reference);
    final series = buildDaySeries(summary, days: 3);
    expect(series, hasLength(3));
  });
}
