/// MET tabanlı kalori tahmini, saf fonksiyon.
///
/// # Formül
/// ```
/// kcal = MET × 3.5 × vücut ağırlığı (kg) / 200 × süre (dakika)
/// ```
/// Kaynak: Compendium of Physical Activities (Ainsworth ve ark.).
/// Not: Tahmindir; bireysel metabolizma farkları hesaba katılmaz.
library;

import '../../activity/data/models/activity_type.dart';

/// [met] MET değeri, [bodyWeightKg] kg, [duration] süre → tahmini kcal.
double estimatedCalories({
  required double met,
  required double bodyWeightKg,
  required Duration duration,
}) {
  final minutes = duration.inSeconds / 60;
  return met * 3.5 * bodyWeightKg / 200 * minutes;
}

/// [type] için varsayılan MET değeriyle kalori tahmini.
double estimatedCaloriesForType({
  required ActivityType type,
  double bodyWeightKg = 70,
  required Duration duration,
}) {
  return estimatedCalories(
    met: type.metValue,
    bodyWeightKg: bodyWeightKg,
    duration: duration,
  );
}
