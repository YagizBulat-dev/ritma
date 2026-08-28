import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/metrics/calculators/home_summary_calculator.dart';
import 'package:ritma/metrics/models/rhythm_goal.dart';

ActivityRecord _record(
  String id,
  ActivityType type,
  DateTime startedAt, {
  double meters = 5000,
  int minutes = 30,
}) {
  return ActivityRecord(
    id: id,
    userId: 'u1',
    type: type,
    startedAt: startedAt,
    duration: Duration(minutes: minutes),
    distanceMeters: meters,
    avgSpeedKmh: (meters / 1000) / (minutes / 60),
    calories: 300,
    createdAt: startedAt,
  );
}

void main() {
  final reference = DateTime(2026, 8, 13, 12, 0);
  final goal = RhythmGoal(weeklyTargetSessions: 3, weeklyTargetMinutes: 150);

  group('calculateHomeSummary', () {
    test('bugün / hafta / ay / toplam ve ritim skorunu doğru toplar', () {
      final records = [
        _record('t1', ActivityType.run, DateTime(2026, 8, 13, 7, 0)),
        _record(
          't2',
          ActivityType.walk,
          DateTime(2026, 8, 13, 18, 0),
          meters: 3000,
          minutes: 45,
        ),
        _record(
          'y1',
          ActivityType.bike,
          DateTime(2026, 8, 12, 8, 0),
          meters: 15000,
          minutes: 40,
        ),
        _record(
          'w1',
          ActivityType.walk,
          DateTime(2026, 8, 7, 8, 0),
          meters: 2000,
          minutes: 30,
        ),
        _record('old1', ActivityType.run, DateTime(2026, 7, 20, 8, 0)),
      ];

      final summary = calculateHomeSummary(
        records: records,
        referenceDate: reference,
        goal: goal,
        recentLimit: 5,
      );

      // Bugün: 2 aktivite (5 km + 3 km).
      expect(summary.today.activityCount, 2);
      expect(summary.today.totalDistanceMeters, closeTo(8000, 0.01));
      expect(summary.today.activeDayCount, 1);

      // Hafta (7-13 Ağu): 4 aktivite (w1 dahil, old1 hariç).
      expect(summary.week.activityCount, 4);
      expect(summary.week.totalDistanceMeters, closeTo(25000, 0.01));

      // Ay (Ağu): 4 aktivite.
      expect(summary.month.activityCount, 4);

      // Toplam: 5 aktivite.
      expect(summary.total.activityCount, 5);
      expect(summary.total.totalDistanceMeters, closeTo(30000, 0.01));
      expect(summary.total.totalDuration, const Duration(minutes: 175));

      // Ritim skoru [0,100] aralığında, pozitif aktivite verisiyle > 0.
      expect(summary.rhythmScore, inInclusiveRange(0, 100));
      expect(summary.rhythmScore, greaterThan(0));

      // Son aktiviteler tarihe göre azalan sıralı.
      expect(summary.recent.first.id, 't2');
      expect(summary.recent.last.id, 'old1');
      expect(summary.recent, hasLength(5));
    });

    test('recentLimit son aktivite sayısını sınırlar', () {
      final records = [
        _record('a', ActivityType.run, DateTime(2026, 8, 13, 7, 0)),
        _record('b', ActivityType.run, DateTime(2026, 8, 12, 7, 0)),
        _record('c', ActivityType.run, DateTime(2026, 8, 11, 7, 0)),
      ];
      final summary = calculateHomeSummary(
        records: records,
        referenceDate: reference,
        goal: goal,
        recentLimit: 2,
      );
      expect(summary.recent, hasLength(2));
    });

    test('boş kayıt listesi sıfır özet ve 0 skor üretir', () {
      final summary = calculateHomeSummary(
        records: const [],
        referenceDate: reference,
        goal: goal,
      );
      expect(summary.today.activityCount, 0);
      expect(summary.week.totalDistanceMeters, 0);
      expect(summary.month.activityCount, 0);
      expect(summary.total.activityCount, 0);
      expect(summary.rhythmScore, 0);
      expect(summary.recent, isEmpty);
    });

    test('bugün dışındaki kayıtlar bugün özetine girmez', () {
      final records = [
        _record('yesterday', ActivityType.run, DateTime(2026, 8, 12, 7, 0)),
      ];
      final summary = calculateHomeSummary(
        records: records,
        referenceDate: reference,
        goal: goal,
      );
      expect(summary.today.activityCount, 0);
      expect(summary.week.activityCount, 1);
    });
  });
}
