/// Aktivite metriklerini kullanıcıya gösterilebilir metne çeviren saf
/// biçimlendirme yardımcıları.
///
/// Bu modül UI'dan bağımsızdır (yalnızca `dart:core`); kolayca test edilir.
library;

/// Süreyi `h:mm:ss` (saat varsa) ya da `mm:ss` olarak biçimlendirir.
String formatActivityDuration(Duration duration) {
  final h = duration.inHours;
  final m = duration.inMinutes.remainder(60);
  final s = duration.inSeconds.remainder(60);
  final mm = m.toString().padLeft(2, '0');
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) return '$h:$mm:$ss';
  return '$mm:$ss';
}

/// Metre cinsinden mesafeyi `850 m` (1 km altı) ya da `12,34 km` biçiminde verir.
String formatDistanceMeters(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  final km = meters / 1000;
  return '${km.toStringAsFixed(2)} km';
}

/// km/sa hızı `6,7 km/sa` biçiminde verir. Tanımsız değer için `—`.
String formatSpeedKmh(double? kmh) {
  if (kmh == null || kmh.isNaN || kmh <= 0) return '—';
  return '${kmh.toStringAsFixed(1)} km/sa';
}

/// Koşu temposunu (sn/km) kompakt `6:00` biçiminde verir; alt etikette
/// `dk/km` gösterilir. Tanımsız değer için `—`.
String formatPaceCompact(double? secondsPerKm) {
  if (secondsPerKm == null || secondsPerKm.isNaN || secondsPerKm <= 0) {
    return '—';
  }
  final total = secondsPerKm.round();
  final minutes = total ~/ 60;
  final seconds = total % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

/// Kaloriyi `12 kcal` biçiminde verir.
String formatCalories(double calories) => '${calories.round()} kcal';

/// Tarih/saati `13 Ağu 2026 · 09:14` biçiminde verir (yerel saat).
String formatActivityDateTime(DateTime dateTime) {
  const months = [
    'Oca',
    'Şub',
    'Mar',
    'Nis',
    'May',
    'Haz',
    'Tem',
    'Ağu',
    'Eyl',
    'Eki',
    'Kas',
    'Ara',
  ];
  final hh = dateTime.hour.toString().padLeft(2, '0');
  final mm = dateTime.minute.toString().padLeft(2, '0');
  return '${dateTime.day} ${months[dateTime.month - 1]} ${dateTime.year} · $hh:$mm';
}
