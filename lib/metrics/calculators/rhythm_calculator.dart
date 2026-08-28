/// Ritim (ritma) skoru hesaplayıcısı — saf fonksiyon.
///
/// Son aktivite geçmişine ve haftalık hedefe dayalı, [0,100] aralığında
/// kademeli bir skor üretir. Streak mantığı YOKTUR: boş bir gün skoru
/// düşürmez, yalnızca katkı vermez; hiçbir gün negatif katkı yapmaz.
library;

import '../../activity/data/models/activity_record.dart';
import '../../core/utils/date_utils.dart';
import '../models/rhythm_goal.dart';

/// Ritim skorunu [referenceDate]'e göre hesaplar.
///
/// # Tasarım ilkeleri
/// - **Ceza yok**: boş günler 0 katkı yapar. Skor yalnızca aktivite
///   eklendikçe artabilir (monoton azalmayan).
/// - **Kademelilik**: skor doyma noktalarına yumuşak yaklaşır; tek bir
///   "kaçırılan" gün skoru çökertmez.
/// - **İki pencere**: son 7 gün "güncel enerjiyi", son 30 gün "temel
///   tutarlılığı" temsil eder.
/// - **Hedef bilgisi**: [RhythmGoal] haftalık oturum ve dakika hedefini
///   skora bağlar.
///
/// # Formül
/// ```
/// recent = 0.5 * clamp01(aktifGün7 / haftalıkHedefOturum)
///        + 0.5 * clamp01(dk7 / haftalıkHedefDk)
/// trend  = 0.5 * clamp01(aktifGün30 / 15)
///        + 0.5 * clamp01(dk30 / (haftalıkHedefDk * 4))
/// skor   = (100 * (0.6 * recent + 0.4 * trend)).round() ∈ [0, 100]
/// ```
/// - `aktifGün7/30`: ilgili pencerede en az bir aktivite bulunan gün sayısı.
/// - `dk7/30`: ilgili penceredeki toplam aktivite süresi (dakika).
/// - Doyma: 30 günde 15 aktif gün ya da haftalık dakika hedefinin 4 katı,
///   trend bileşenini tam puana çıkarır; tek mükemmel hafta skoru ~70'e
///   taşır ve 30 günlük sağlam tabanla 100'e yaklaşır.
int calculateRhythmScore({
  required List<ActivityRecord> records,
  required DateTime referenceDate,
  required RhythmGoal goal,
}) {
  final ref = startOfDay(referenceDate);
  final from7 = DateTime(ref.year, ref.month, ref.day - 6);
  final from30 = DateTime(ref.year, ref.month, ref.day - 29);

  final activeDays7 = <String>{};
  final activeDays30 = <String>{};
  var minutes7 = 0.0;
  var minutes30 = 0.0;

  for (final record in records) {
    final day = startOfDay(record.startedAt);
    if (day.isBefore(from30) || day.isAfter(ref)) continue;
    final key = dateKey(day);
    activeDays30.add(key);
    minutes30 += record.duration.inSeconds / 60;
    if (!day.isBefore(from7)) {
      activeDays7.add(key);
      minutes7 += record.duration.inSeconds / 60;
    }
  }

  final targetSessions = goal.safeWeeklyTargetSessions;
  final targetMinutes = goal.safeWeeklyTargetMinutes;

  final recent = _clamp01(
    0.5 * (activeDays7.length / targetSessions) +
        0.5 * (minutes7 / targetMinutes),
  );
  final trend = _clamp01(
    0.5 * (activeDays30.length / 15) + 0.5 * (minutes30 / (targetMinutes * 4)),
  );
  final raw = 100 * (0.6 * recent + 0.4 * trend);
  return raw.round().clamp(0, 100);
}

double _clamp01(double value) => value.clamp(0.0, 1.0);
