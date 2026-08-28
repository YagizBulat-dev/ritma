/// Tarih yardımcıları.
///
/// Alışkanlık günleri bir an (timestamp) değil, kullanıcının yerel takvim
/// günüdür. Bu nedenle tüm gün karşılaştırmaları saat bilgisini atar ve
/// Firestore belge kimliklerinde [dateKey] kullanılır. UTC bir değer gelse
/// bile, değer taşınmadan kendi takvim bileşenleriyle canonical anahtar
/// üretilir; böylece gün anahtarı saat/dakika farklarından etkilenmez.
library;

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

/// Ekranlar ve hesaplamalar için tek bir yerel takvim günü referansı üretir.
DateTime today([DateTime? clock]) => startOfDay(clock ?? DateTime.now());

DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

/// `yyyy-MM-dd` biçiminde deterministik gün anahtarı.
String dateKey(DateTime d) {
  final day = startOfDay(d);
  final mm = day.month.toString().padLeft(2, '0');
  final dd = day.day.toString().padLeft(2, '0');
  return '${day.year}-$mm-$dd';
}

/// Bir check-in için uygulama ve Firestore rules tarafından paylaşılan kimlik.
String checkInDocumentId({
  required String userId,
  required String habitId,
  required DateTime date,
}) => '${userId}_${habitId}_${dateKey(date)}';

/// Firestore'da takvim günlerini saat diliminden bağımsız UTC gün başı saklar.
DateTime canonicalDayTimestamp(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);
