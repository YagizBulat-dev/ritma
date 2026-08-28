import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/metrics/calculators/pace_calculator.dart';
import 'package:ritma/metrics/calculators/speed_calculator.dart';

void main() {
  group('runPaceSecondsPerKm', () {
    test('5 km / 30 dk → 360 sn/km', () {
      expect(
        runPaceSecondsPerKm(
          distanceMeters: 5000,
          duration: const Duration(minutes: 30),
        ),
        closeTo(360, 0.001),
      );
    });

    test('10 km / 50 dk → 300 sn/km (5:00 tempo)', () {
      expect(
        runPaceSecondsPerKm(
          distanceMeters: 10000,
          duration: const Duration(minutes: 50),
        ),
        closeTo(300, 0.001),
      );
    });

    test('mesafe sıfır/negatif ise null döner', () {
      expect(
        runPaceSecondsPerKm(
          distanceMeters: 0,
          duration: const Duration(minutes: 10),
        ),
        isNull,
      );
      expect(
        runPaceSecondsPerKm(
          distanceMeters: -100,
          duration: const Duration(minutes: 10),
        ),
        isNull,
      );
    });

    test('süre sıfır ise null döner', () {
      expect(
        runPaceSecondsPerKm(distanceMeters: 5000, duration: Duration.zero),
        isNull,
      );
    });
  });

  group('formatPaceSecondsPerKm', () {
    test('360 → "6:00 / km"', () {
      expect(formatPaceSecondsPerKm(360), '6:00 / km');
    });

    test('300 → "5:00 / km"', () {
      expect(formatPaceSecondsPerKm(300), '5:00 / km');
    });

    test('365.7 yuvarlanır → "6:06 / km"', () {
      expect(formatPaceSecondsPerKm(365.7), '6:06 / km');
    });

    test('saniye tek haneli ise sıfırla doldurur → "4:05 / km"', () {
      expect(formatPaceSecondsPerKm(245), '4:05 / km');
    });
  });

  group('averageSpeedKmh', () {
    test('5 km / 30 dk → 10 km/sa', () {
      expect(
        averageSpeedKmh(
          distanceMeters: 5000,
          duration: const Duration(minutes: 30),
        ),
        closeTo(10, 0.001),
      );
    });

    test('10 km / 60 dk → 10 km/sa', () {
      expect(
        averageSpeedKmh(
          distanceMeters: 10000,
          duration: const Duration(hours: 1),
        ),
        closeTo(10, 0.001),
      );
    });

    test('süre sıfır ise null döner', () {
      expect(
        averageSpeedKmh(distanceMeters: 5000, duration: Duration.zero),
        isNull,
      );
    });

    test('sıfır mesafe → 0 km/sa', () {
      expect(
        averageSpeedKmh(
          distanceMeters: 0,
          duration: const Duration(minutes: 10),
        ),
        0,
      );
    });
  });
}
