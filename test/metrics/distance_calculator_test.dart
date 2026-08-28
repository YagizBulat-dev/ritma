import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/metrics/calculators/distance_calculator.dart';

void main() {
  group('haversineDistanceMeters', () {
    test('aynı koordinat için 0 döner', () {
      expect(
        haversineDistanceMeters(lat1: 41.0, lon1: 29.0, lat2: 41.0, lon2: 29.0),
        0,
      );
    });

    test('ekvatorda 1 derece boylam ≈ 111.2 km', () {
      final d = haversineDistanceMeters(lat1: 0, lon1: 0, lat2: 0, lon2: 1);
      expect(d, closeTo(111195, 5));
    });

    test('meridyen boyunca 1 derece enlem ≈ 111.2 km', () {
      final d = haversineDistanceMeters(lat1: 0, lon1: 0, lat2: 1, lon2: 0);
      expect(d, closeTo(111195, 5));
    });

    test('İstanbul-Ankara mesafesi ≈ 351 km aralığındadır', () {
      final d = haversineDistanceMeters(
        lat1: 41.0082,
        lon1: 28.9784,
        lat2: 39.9334,
        lon2: 32.8597,
      );
      expect(d, greaterThan(300000));
      expect(d, lessThan(400000));
    });

    test('simetriktir', () {
      final a = haversineDistanceMeters(
        lat1: 40.0,
        lon1: 30.0,
        lat2: 39.5,
        lon2: 31.0,
      );
      final b = haversineDistanceMeters(
        lat1: 39.5,
        lon1: 31.0,
        lat2: 40.0,
        lon2: 30.0,
      );
      expect(a, b);
    });

    test('negatif koordinatlarla da tutarlıdır', () {
      final d = haversineDistanceMeters(
        lat1: -33.86,
        lon1: -70.6,
        lat2: -33.87,
        lon2: -70.61,
      );
      expect(d, greaterThan(1000));
      expect(d, lessThan(3000));
    });
  });
}
