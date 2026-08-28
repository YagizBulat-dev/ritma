/// Koşu temposu hesaplamaları, saf fonksiyonlar.
library;

/// Koşu temposu: kilometre başına saniye.
///
/// Mesafe 0 (ya da negatif) veya süre 0 ise tempo tanımsızdır → null döner.
double? runPaceSecondsPerKm({
  required double distanceMeters,
  required Duration duration,
}) {
  if (distanceMeters <= 0 || duration.inSeconds <= 0) return null;
  return duration.inSeconds / (distanceMeters / 1000);
}

/// Saniye cinsinden km temposunu `d:dk:ss / km` biçiminde metne çevirir.
/// (örn. 360 → `6:00 / km`)
String formatPaceSecondsPerKm(double secondsPerKm) {
  final totalSeconds = secondsPerKm.round();
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  final ss = seconds.toString().padLeft(2, '0');
  return '$minutes:$ss / km';
}
