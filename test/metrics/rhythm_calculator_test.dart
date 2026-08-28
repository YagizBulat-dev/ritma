import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/metrics/calculators/rhythm_calculator.dart';
import 'package:ritma/metrics/models/rhythm_goal.dart';

/// Referans güne [daysAgo] gün uzakta, sabah 9:00'da başlayan bir kayıt.
ActivityRecord _record(
  DateTime reference,
  int daysAgo, {
  Duration duration = const Duration(minutes: 30),
}) {
  final startedAt = DateTime(
    reference.year,
    reference.month,
    reference.day - daysAgo,
    9,
  );
  return ActivityRecord(
    id: 'a$daysAgo',
    userId: 'u1',
    type: ActivityType.run,
    startedAt: startedAt,
    duration: duration,
    distanceMeters: 5000,
    avgSpeedKmh: 10,
    calories: 300,
    createdAt: startedAt,
  );
}

void main() {
  final reference = DateTime(2026, 8, 13);
  const goal = RhythmGoal(weeklyTargetSessions: 3, weeklyTargetMinutes: 150);

  group('calculateRhythmScore', () {
    test('hiç aktivite yoksa skor 0 olur', () {
      expect(
        calculateRhythmScore(
          records: const [],
          referenceDate: reference,
          goal: goal,
        ),
        0,
      );
    });

    test('30 günün tamamı aktifse skor 100 olur', () {
      final records = [for (var i = 0; i < 30; i++) _record(reference, i)];
      final score = calculateRhythmScore(
        records: records,
        referenceDate: reference,
        goal: goal,
      );
      expect(score, 100);
    });

    test('haftalık hedefe tam uyum (3 oturum / 150 dk) → 69', () {
      // Son 7 günde 3 farklı gün, toplam 150 dk.
      final records = [
        _record(reference, 1, duration: const Duration(minutes: 60)),
        _record(reference, 3, duration: const Duration(minutes: 45)),
        _record(reference, 6, duration: const Duration(minutes: 45)),
      ];
      final score = calculateRhythmScore(
        records: records,
        referenceDate: reference,
        goal: goal,
      );
      expect(score, 69);
    });

    test('tek aktif gün düşük ama sıfır olmayan skor üretir (kademeli)', () {
      final records = [_record(reference, 2)];
      final score = calculateRhythmScore(
        records: records,
        referenceDate: reference,
        goal: goal,
      );
      expect(score, 18);
    });

    test('aktivite arttıkça skor monoton azalmaz (boş gün cezası yok)', () {
      final light = [_record(reference, 6), _record(reference, 3)];
      final heavier = [...light, _record(reference, 1)];
      final lightScore = calculateRhythmScore(
        records: light,
        referenceDate: reference,
        goal: goal,
      );
      final heavierScore = calculateRhythmScore(
        records: heavier,
        referenceDate: reference,
        goal: goal,
      );
      expect(lightScore, 37);
      expect(heavierScore, 55);
      expect(heavierScore, greaterThanOrEqualTo(lightScore));
    });

    test('kayıt silmek skoru artırmaz (dahil etme yönlü monotonluk)', () {
      final full = [
        _record(reference, 1),
        _record(reference, 2),
        _record(reference, 4),
        _record(reference, 8),
        _record(reference, 20),
      ];
      final fullScore = calculateRhythmScore(
        records: full,
        referenceDate: reference,
        goal: goal,
      );
      for (var i = 0; i < full.length; i++) {
        final subset = [...full]..removeAt(i);
        final subsetScore = calculateRhythmScore(
          records: subset,
          referenceDate: reference,
          goal: goal,
        );
        expect(subsetScore, lessThanOrEqualTo(fullScore));
      }
    });

    test('aradaki boşluklar skoru çökertmez (cezalandırıcı streak yok)', () {
      // Son 7 günde hiç aktivite yok ama 30 günlük pencerede 3 eski oturum var.
      final records = [
        _record(reference, 27),
        _record(reference, 28),
        _record(reference, 29),
      ];
      final score = calculateRhythmScore(
        records: records,
        referenceDate: reference,
        goal: goal,
      );
      // 0 değil; eski temel küçük bir kredi taşır, ama ceza uygulanmaz.
      expect(score, 7);
      expect(score, greaterThan(0));
    });

    test(
      'hedef sıfır/negatif olsa bile güvenli çalışır (bölme hatası yok)',
      () {
        const zeroGoal = RhythmGoal(
          weeklyTargetSessions: 0,
          weeklyTargetMinutes: 0,
        );
        final records = [
          _record(reference, 1),
          _record(reference, 2),
          _record(reference, 3),
        ];
        final score = calculateRhythmScore(
          records: records,
          referenceDate: reference,
          goal: zeroGoal,
        );
        expect(score, inInclusiveRange(0, 100));
      },
    );

    test('skor her zaman [0,100] aralığında kalır (aşırı veri dahil)', () {
      final extreme = [
        for (var i = 0; i < 60; i++)
          for (var j = 0; j < 5; j++)
            _record(reference, i, duration: const Duration(hours: 3)),
      ];
      final score = calculateRhythmScore(
        records: extreme,
        referenceDate: reference,
        goal: goal,
      );
      expect(score, 100);
      expect(score, inInclusiveRange(0, 100));
    });

    test('pencerenin dışındaki kayıtlar skoru etkilemez', () {
      final inside = [_record(reference, 2)];
      final outside = _record(reference, 31); // 30 günlük pencerenin dışı
      final withOutside = [...inside, outside];
      final a = calculateRhythmScore(
        records: inside,
        referenceDate: reference,
        goal: goal,
      );
      final b = calculateRhythmScore(
        records: withOutside,
        referenceDate: reference,
        goal: goal,
      );
      expect(a, b);
    });

    test(
      'hedefi aşan bir hafta skoru yükseltir ama 30 günlük taban olmadan 100 yapmaz',
      () {
        // Tek mükemmel hafta: her gün 30 dk.
        final records = [for (var i = 0; i < 7; i++) _record(reference, i)];
        final score = calculateRhythmScore(
          records: records,
          referenceDate: reference,
          goal: goal,
        );
        expect(score, 76);
        expect(score, greaterThan(60));
        expect(score, lessThan(100));
      },
    );
  });
}
