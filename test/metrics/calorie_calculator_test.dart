import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/metrics/calculators/calorie_calculator.dart';

void main() {
  group('estimatedCalories', () {
    test('run MET 9.8, 70 kg, 30 dk → 360.15 kcal', () {
      final kcal = estimatedCalories(
        met: ActivityType.run.metValue,
        bodyWeightKg: 70,
        duration: const Duration(minutes: 30),
      );
      expect(kcal, closeTo(360.15, 0.001));
    });

    test('walk MET 3.5, 70 kg, 60 dk → 257.25 kcal', () {
      final kcal = estimatedCalories(
        met: ActivityType.walk.metValue,
        bodyWeightKg: 70,
        duration: const Duration(hours: 1),
      );
      expect(kcal, closeTo(257.25, 0.001));
    });

    test('süre arttıkça kalori doğrusal artar', () {
      final half = estimatedCalories(
        met: 9.8,
        bodyWeightKg: 70,
        duration: const Duration(minutes: 15),
      );
      final full = estimatedCalories(
        met: 9.8,
        bodyWeightKg: 70,
        duration: const Duration(minutes: 30),
      );
      expect(full, closeTo(half * 2, 0.001));
    });

    test('sıfır süre → 0 kcal', () {
      expect(
        estimatedCalories(met: 9.8, bodyWeightKg: 70, duration: Duration.zero),
        0,
      );
    });

    test('sıfır ağırlık → 0 kcal', () {
      expect(
        estimatedCalories(
          met: 9.8,
          bodyWeightKg: 0,
          duration: const Duration(minutes: 30),
        ),
        0,
      );
    });
  });

  group('estimatedCaloriesForType', () {
    test('run varsayılan MET ile aynı sonucu verir', () {
      final kcal = estimatedCaloriesForType(
        type: ActivityType.run,
        bodyWeightKg: 70,
        duration: const Duration(minutes: 30),
      );
      expect(kcal, closeTo(360.15, 0.001));
    });

    test('türlerin MET değeri sonucu ölçeklendirir', () {
      final walk = estimatedCaloriesForType(
        type: ActivityType.walk,
        bodyWeightKg: 70,
        duration: const Duration(minutes: 30),
      );
      final bike = estimatedCaloriesForType(
        type: ActivityType.bike,
        bodyWeightKg: 70,
        duration: const Duration(minutes: 30),
      );
      final run = estimatedCaloriesForType(
        type: ActivityType.run,
        bodyWeightKg: 70,
        duration: const Duration(minutes: 30),
      );
      expect(walk, closeTo(128.625, 0.001));
      expect(bike, closeTo(275.625, 0.001));
      expect(run, closeTo(360.15, 0.001));
    });
  });
}
