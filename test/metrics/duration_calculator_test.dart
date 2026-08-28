import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/metrics/calculators/duration_calculator.dart';

void main() {
  group('durationBetween', () {
    final start = DateTime(2026, 8, 13, 7, 0);

    test('pozitif farkı döner', () {
      expect(
        durationBetween(start, start.add(const Duration(minutes: 45))),
        const Duration(minutes: 45),
      );
    });

    test('eşit zamanlar sıfır döner', () {
      expect(durationBetween(start, start), Duration.zero);
    });

    test('negatif fark sıfıra kırpılır', () {
      expect(
        durationBetween(start, start.subtract(const Duration(minutes: 10))),
        Duration.zero,
      );
    });

    test('saniye hassasiyetini korur', () {
      final d = durationBetween(
        start,
        start.add(const Duration(hours: 1, minutes: 2, seconds: 3)),
      );
      expect(d.inSeconds, 3723);
    });
  });
}
