import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/track_point.dart';
import 'package:ritma/activity/domain/track_math.dart';

TrackPoint _point(double lat, double lng, {required DateTime ts}) {
  return TrackPoint(latitude: lat, longitude: lng, timestamp: ts);
}

void main() {
  final t0 = DateTime(2026, 8, 13, 7, 0);

  group('haversineDistanceMetersBetween', () {
    test('aynı nokta için 0 döner', () {
      final a = _point(41.0, 29.0, ts: t0);
      expect(haversineDistanceMetersBetween(a, a), 0);
    });

    test('simetriktir: d(a,b) == d(b,a)', () {
      final a = _point(41.0082, 28.9784, ts: t0);
      final b = _point(39.9334, 32.8597, ts: t0);
      expect(
        haversineDistanceMetersBetween(a, b),
        haversineDistanceMetersBetween(b, a),
      );
    });
  });

  group('totalRouteDistanceMeters', () {
    test('boş ve tek nokta 0 döner', () {
      expect(totalRouteDistanceMeters(const []), 0);
      expect(totalRouteDistanceMeters([_point(0, 0, ts: t0)]), 0);
    });

    test('ardışık segmentler toplanır (ekvator boyunca ~11.1 km/0.1°)', () {
      final points = [
        _point(0, 0, ts: t0),
        _point(0, 0.1, ts: t0.add(const Duration(minutes: 10))),
        _point(0, 0.2, ts: t0.add(const Duration(minutes: 20))),
      ];
      // Her segment ≈ 11119.5 m → toplam ≈ 22239 m.
      expect(totalRouteDistanceMeters(points), closeTo(22239.0, 30));
    });

    test('aynı noktaların tekrarı mesafeyi sıfırlar', () {
      final points = [
        _point(41.0, 29.0, ts: t0),
        _point(41.0, 29.0, ts: t0.add(const Duration(minutes: 5))),
        _point(41.0, 29.0, ts: t0.add(const Duration(minutes: 10))),
      ];
      expect(totalRouteDistanceMeters(points), closeTo(0, 0.0001));
    });
  });

  group('trackDuration', () {
    test('ilk ve son nokta arası süreyi döner', () {
      final points = [
        _point(0, 0, ts: t0),
        _point(0, 0.01, ts: t0.add(const Duration(minutes: 12))),
        _point(0, 0.02, ts: t0.add(const Duration(minutes: 25))),
      ];
      expect(trackDuration(points), const Duration(minutes: 25));
    });

    test('yetersiz nokta sıfır süre döner', () {
      expect(trackDuration(const []), Duration.zero);
      expect(trackDuration([_point(0, 0, ts: t0)]), Duration.zero);
    });

    test('ters zaman sırası sıfıra kırpılır (negatif süre yok)', () {
      final points = [
        _point(0, 0, ts: t0),
        _point(0, 0.01, ts: t0.subtract(const Duration(minutes: 5))),
      ];
      expect(trackDuration(points), Duration.zero);
    });
  });
}
