import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/activity/data/models/track_point.dart';

TrackPoint _point(double lat, double lng, {DateTime? ts, double? alt}) {
  return TrackPoint(
    latitude: lat,
    longitude: lng,
    altitudeMeters: alt,
    timestamp: ts ?? DateTime(2026, 8, 13, 7, 0),
  );
}

void main() {
  final startedAt = DateTime(2026, 8, 13, 7, 0);
  final base = ActivityRecord(
    id: 'rec1',
    userId: 'u1',
    type: ActivityType.run,
    title: 'Sabah koşusu',
    startedAt: startedAt,
    duration: const Duration(minutes: 30),
    distanceMeters: 5000,
    avgSpeedKmh: 10,
    avgPaceSecondsPerKm: 360,
    calories: 360.15,
    maxSpeedKmh: 12.5,
    elevationGainMeters: 45,
    points: [
      _point(41.0, 29.0),
      _point(41.01, 29.01, ts: startedAt.add(const Duration(minutes: 30))),
    ],
    note: 'Tempo iyiydi',
    createdAt: startedAt,
  );

  group('ActivityRecord', () {
    test('Equatable: tüm alanlar props kapsamındadır', () {
      final clone = ActivityRecord(
        id: base.id,
        userId: base.userId,
        type: base.type,
        title: base.title,
        startedAt: base.startedAt,
        duration: base.duration,
        distanceMeters: base.distanceMeters,
        avgSpeedKmh: base.avgSpeedKmh,
        avgPaceSecondsPerKm: base.avgPaceSecondsPerKm,
        calories: base.calories,
        maxSpeedKmh: base.maxSpeedKmh,
        elevationGainMeters: base.elevationGainMeters,
        points: base.points,
        note: base.note,
        createdAt: base.createdAt,
      );
      expect(clone, base);
      expect(base.copyWith(title: 'Yeni başlık') == base, isFalse);
    });

    test('toJson/fromJson yuvarlak çevrim tüm alanları korur', () {
      final json = base.toJson();
      final decoded = ActivityRecord.fromJson({...json, 'id': base.id});
      expect(decoded, base);
    });

    test(
      'toJson id içermez (doküman anahtarıdır) ve timestamplar Firestore tipindedir',
      () {
        final json = base.toJson();
        expect(json.containsKey('id'), isFalse);
        expect(json['startedAt'], isA<Timestamp>());
        expect(json['createdAt'], isA<Timestamp>());
        expect(json['points'], isA<List>());
        expect((json['points'] as List).first['ts'], isA<Timestamp>());
      },
    );

    test(
      'fromJson eksik opsiyonel alanları güvenli varsayılanlarla doldurur',
      () {
        final decoded = ActivityRecord.fromJson({
          'userId': 'u1',
          'type': 'run',
          'startedAt': Timestamp.fromDate(startedAt),
          'durationSeconds': 1800,
          'distanceMeters': 5000.0,
          'avgSpeedKmh': 10.0,
          'calories': 360.15,
          'createdAt': Timestamp.fromDate(startedAt),
        });
        expect(decoded.id, '');
        expect(decoded.title, isNull);
        expect(decoded.avgPaceSecondsPerKm, isNull);
        expect(decoded.maxSpeedKmh, isNull);
        expect(decoded.elevationGainMeters, isNull);
        expect(decoded.points, isEmpty);
        expect(decoded.pointsSampled, isFalse);
        expect(decoded.updatedAt, isNull);
      },
    );

    test('endedAt = startedAt + duration', () {
      expect(base.endedAt, startedAt.add(const Duration(minutes: 30)));
    });

    test(
      'computed: noktalardan mesafe, süre, hız, tempo ve kalori hesaplar',
      () {
        // Ekvator boyunca ~0.1 derece → ~11.1 km.
        final t0 = startedAt;
        final points = [
          _point(0, 0, ts: t0),
          _point(0, 0.05, ts: t0.add(const Duration(minutes: 15))),
          _point(0, 0.1, ts: t0.add(const Duration(minutes: 30))),
        ];
        final computed = ActivityRecord.computed(
          id: 'rec2',
          userId: 'u1',
          type: ActivityType.run,
          startedAt: startedAt,
          points: points,
          bodyWeightKg: 70,
        );
        expect(computed.duration, const Duration(minutes: 30));
        expect(computed.distanceMeters, closeTo(11119.5, 20));
        // 11.12 km / 0.5 sa = 22.24 km/sa
        expect(computed.avgSpeedKmh, closeTo(22.24, 0.1));
        // 1800 sn / 11.119 km = 161.9 sn/km
        expect(computed.avgPaceSecondsPerKm, closeTo(161.9, 0.5));
        // run MET 9.8 → 9.8*3.5*70/200*30 = 360.15 kcal
        expect(computed.calories, closeTo(360.15, 0.01));
      },
    );

    test('computed: boş rota tüm metrikleri sıfır/null üretir', () {
      final computed = ActivityRecord.computed(
        id: 'rec3',
        userId: 'u1',
        type: ActivityType.walk,
        startedAt: startedAt,
      );
      expect(computed.duration, Duration.zero);
      expect(computed.distanceMeters, 0);
      expect(computed.avgSpeedKmh, 0);
      expect(computed.avgPaceSecondsPerKm, isNull);
      expect(computed.calories, 0);
    });

    test('copyWith alanları günceller ve noktayı değiştirmez', () {
      final updated = base.copyWith(
        title: 'Akşam koşusu',
        duration: const Duration(minutes: 45),
        distanceMeters: 8000,
      );
      expect(updated.id, base.id);
      expect(updated.userId, base.userId);
      expect(updated.title, 'Akşam koşusu');
      expect(updated.duration, const Duration(minutes: 45));
      expect(updated.distanceMeters, 8000);
      expect(updated.points, base.points);
    });
  });

  group('ActivityRecord.downsamplePoints', () {
    final manyPoints = List.generate(1500, (i) {
      return _point(0, i * 0.00001, ts: startedAt.add(Duration(seconds: i)));
    });

    test('sınır altı liste aynen döner', () {
      final small = [_point(1, 1), _point(2, 2)];
      final result = ActivityRecord.downsamplePoints(small, max: 1000);
      expect(result, small);
      expect(
        identical(result, small),
        isFalse,
      ); // kopyalanır, orijinal değişmez
    });

    test('boş liste boş döner', () {
      expect(ActivityRecord.downsamplePoints(const [], max: 1000), isEmpty);
    });

    test('1500 nokta 1000 noktaya örneklenir', () {
      final result = ActivityRecord.downsamplePoints(manyPoints);
      expect(result.length, ActivityRecord.kMaxEmbeddedPoints);
    });

    test('ilk ve son nokta korunur', () {
      final result = ActivityRecord.downsamplePoints(manyPoints);
      expect(result.first, manyPoints.first);
      expect(result.last, manyPoints.last);
    });

    test('örnekleme monoton zaman sırasını korur', () {
      final result = ActivityRecord.downsamplePoints(manyPoints);
      for (var i = 1; i < result.length; i++) {
        expect(result[i].timestamp.isAfter(result[i - 1].timestamp), isTrue);
      }
    });

    test('max=1 ise yalnızca ilk nokta döner', () {
      final result = ActivityRecord.downsamplePoints(manyPoints, max: 1);
      expect(result, [manyPoints.first]);
    });
  });
}
