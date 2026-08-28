import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/metrics/calculators/type_summary_calculator.dart';

ActivityRecord _record(
  String id,
  ActivityType type,
  DateTime startedAt, {
  double meters = 5000,
}) {
  return ActivityRecord(
    id: id,
    userId: 'u1',
    type: type,
    startedAt: startedAt,
    duration: const Duration(minutes: 30),
    distanceMeters: meters,
    avgSpeedKmh: 10,
    calories: 300,
    createdAt: startedAt,
  );
}

void main() {
  final from = DateTime(2026, 8, 1);
  final to = DateTime(2026, 8, 31);

  test('tür bazında sayı / mesafe / süre toplar', () {
    final records = [
      _record('r1', ActivityType.run, DateTime(2026, 8, 5, 7, 0), meters: 5000),
      _record(
        'r2',
        ActivityType.run,
        DateTime(2026, 8, 10, 7, 0),
        meters: 7000,
      ),
      _record(
        'w1',
        ActivityType.walk,
        DateTime(2026, 8, 6, 7, 0),
        meters: 2000,
      ),
      _record(
        'b1',
        ActivityType.bike,
        DateTime(2026, 8, 7, 7, 0),
        meters: 15000,
      ),
    ];
    final summary = calculateTypeSummary(records, from: from, to: to);

    expect(summary.entries, hasLength(3));

    final run = summary.entries[ActivityType.run]!;
    expect(run.count, 2);
    expect(run.distanceMeters, closeTo(12000, 0.01));
    expect(run.duration, const Duration(minutes: 60));

    expect(summary.entries[ActivityType.walk]!.count, 1);
    expect(
      summary.entries[ActivityType.bike]!.distanceMeters,
      closeTo(15000, 0.01),
    );
  });

  test('sıralama mesafeye göre azalandır', () {
    final records = [
      _record('r1', ActivityType.run, DateTime(2026, 8, 5, 7, 0), meters: 5000),
      _record(
        'b1',
        ActivityType.bike,
        DateTime(2026, 8, 6, 7, 0),
        meters: 15000,
      ),
      _record(
        'w1',
        ActivityType.walk,
        DateTime(2026, 8, 7, 7, 0),
        meters: 2000,
      ),
    ];
    final summary = calculateTypeSummary(records);
    final sorted = summary.sortedByDistance;

    expect(sorted.first.type, ActivityType.bike);
    expect(sorted.last.type, ActivityType.walk);
  });

  test('from/to dışındaki kayıtlar dahil edilmez', () {
    final records = [
      _record('inside', ActivityType.run, DateTime(2026, 8, 10, 7, 0)),
      _record('before', ActivityType.run, DateTime(2026, 7, 31, 7, 0)),
      _record('after', ActivityType.walk, DateTime(2026, 9, 1, 7, 0)),
    ];
    final summary = calculateTypeSummary(records, from: from, to: to);
    expect(summary.entries, hasLength(1));
    expect(summary.entries[ActivityType.run]!.count, 1);
  });

  test('boş liste boş özet üretir', () {
    final summary = calculateTypeSummary(const []);
    expect(summary.isEmpty, isTrue);
    expect(summary.sortedByDistance, isEmpty);
  });
}
