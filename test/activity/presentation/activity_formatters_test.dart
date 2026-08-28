import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/presentation/activity_formatters.dart';

void main() {
  group('formatActivityDuration', () {
    test('saniye düzeyinde mm:ss verir', () {
      expect(formatActivityDuration(const Duration(seconds: 45)), '00:45');
      expect(
        formatActivityDuration(const Duration(minutes: 7, seconds: 5)),
        '07:05',
      );
    });

    test('saat varsa h:mm:ss verir', () {
      expect(
        formatActivityDuration(const Duration(hours: 1, minutes: 2)),
        '1:02:00',
      );
      expect(
        formatActivityDuration(
          const Duration(hours: 2, minutes: 3, seconds: 4),
        ),
        '2:03:04',
      );
    });

    test('sıfır süre 00:00 verir', () {
      expect(formatActivityDuration(Duration.zero), '00:00');
    });
  });

  group('formatDistanceMeters', () {
    test('1 km altı metre olarak gösterilir', () {
      expect(formatDistanceMeters(0), '0 m');
      expect(formatDistanceMeters(850), '850 m');
    });

    test('1 km üzeri iki ondalıklı km gösterilir', () {
      expect(formatDistanceMeters(1000), '1.00 km');
      expect(formatDistanceMeters(12345), '12.35 km');
    });
  });

  group('formatSpeedKmh', () {
    test('bir ondalık km/sa gösterilir', () {
      expect(formatSpeedKmh(6.67), '6.7 km/sa');
    });

    test('tanımsız / sıfır / NaN değer em dash verir', () {
      expect(formatSpeedKmh(null), '—');
      expect(formatSpeedKmh(0), '—');
      expect(formatSpeedKmh(double.nan), '—');
    });
  });

  group('formatPaceCompact', () {
    test('sn/km değeri m:ss biçimine çevrilir', () {
      expect(formatPaceCompact(360), '6:00');
      expect(formatPaceCompact(539.6), '9:00');
      expect(formatPaceCompact(85), '1:25');
    });

    test('tanımsız / sıfır değer em dash verir', () {
      expect(formatPaceCompact(null), '—');
      expect(formatPaceCompact(0), '—');
    });
  });

  group('formatCalories', () {
    test('tam sayı kcal gösterilir', () {
      expect(formatCalories(12.005), '12 kcal');
      expect(formatCalories(0), '0 kcal');
    });
  });

  group('formatActivityDateTime', () {
    test('Türkçe ay kısaltması ve saat/dakika gösterilir', () {
      final dt = DateTime(2026, 8, 13, 9, 4);
      expect(formatActivityDateTime(dt), '13 Ağu 2026 · 09:04');
    });

    test('tek haneli saat ve dakika sıfır dolgulu gösterilir', () {
      final dt = DateTime(2026, 1, 3, 7, 5);
      expect(formatActivityDateTime(dt), '3 Oca 2026 · 07:05');
    });
  });
}
