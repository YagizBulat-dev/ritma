import '../data/models/check_in.dart';
import '../../../core/utils/date_utils.dart';

/// Son 30 gün için 0.0–1.0 aralığında ağırlıklı tutarlılık puanı üretir.
///
/// [referenceDate] dahil son 7 gün puanın %60'ını, ondan önceki 23 gün
/// %40'ını oluşturur. Bir check-in bulunan gün `1.0`, kaydı bulunmayan gün
/// nötr `0.5` kabul edilir. Böylece veri yokluğu başarısızlık sayılmaz ve tek
/// bir eksik kayıt puanda orantısız bir düşüş oluşturmaz.
double calculateConsistencyScore(
  List<CheckIn> checkIns,
  DateTime referenceDate,
) {
  final referenceDay = startOfDay(referenceDate);
  final windowStart = referenceDay.subtract(const Duration(days: 29));
  final recentStart = referenceDay.subtract(const Duration(days: 6));

  final completedDays = checkIns
      .where((checkIn) => checkIn.isCompleted)
      .map((checkIn) => startOfDay(checkIn.date))
      .where((day) => !day.isBefore(windowStart) && !day.isAfter(referenceDay))
      .map(dateKey)
      .toSet();

  final previousScore = _periodScore(
    completedDays,
    windowStart,
    recentStart.subtract(const Duration(days: 1)),
  );
  final recentScore = _periodScore(completedDays, recentStart, referenceDay);

  return (previousScore * 0.4 + recentScore * 0.6).clamp(0.0, 1.0);
}

double _periodScore(Set<String> completedDays, DateTime from, DateTime to) {
  var total = 0.0;
  var dayCount = 0;
  for (
    var day = from;
    !day.isAfter(to);
    day = day.add(const Duration(days: 1))
  ) {
    total += completedDays.contains(dateKey(day)) ? 1.0 : 0.5;
    dayCount++;
  }
  return total / dayCount;
}
