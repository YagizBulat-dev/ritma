/// Hız hesaplamaları, saf fonksiyonlar.
library;

/// Ortalama hız (km/sa).
///
/// Süre 0 (ya da negatif) ise hız tanımsızdır → null döner.
double? averageSpeedKmh({
  required double distanceMeters,
  required Duration duration,
}) {
  if (duration.inSeconds <= 0) return null;
  return distanceMeters / 1000 / (duration.inSeconds / 3600);
}
