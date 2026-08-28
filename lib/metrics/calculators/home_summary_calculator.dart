/// Ana sayfa özeti hesaplayıcısı — saf fonksiyon.
///
/// [ActivityCubit]'ten gelen tüm kayıtlar üzerinden bugün / hafta / ay / toplam
/// özetlerini, ritim skorunu ve son aktiviteleri tek bir [HomeSummary]'de
/// toplar. UI bu hesaplayıcıyı çağırır; hesaplama katmanı UI'dan bağımsızdır
/// ve kolayca test edilir.
library;

import '../../activity/data/models/activity_record.dart';
import '../../core/utils/date_utils.dart';
import '../models/home_summary.dart';
import '../models/rhythm_goal.dart';
import 'rhythm_calculator.dart';
import 'summary_calculator.dart';

/// [referenceDate]'e göre ana sayfa özetini hesaplar.
///
/// [recentLimit] en yeni aktivite listesinin uzunluğunu sınırlar.
HomeSummary calculateHomeSummary({
  required List<ActivityRecord> records,
  required DateTime referenceDate,
  required RhythmGoal goal,
  int recentLimit = 4,
}) {
  final today = startOfDay(referenceDate);
  final recent = List<ActivityRecord>.of(records)
    ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  return HomeSummary(
    today: calculateActivitySummary(records, from: today, to: today),
    week: calculateWeeklySummary(records, referenceDate: referenceDate),
    month: calculateMonthlySummary(records, referenceDate: referenceDate),
    total: calculateActivitySummary(records),
    rhythmScore: calculateRhythmScore(
      records: records,
      referenceDate: referenceDate,
      goal: goal,
    ),
    recent: recent.take(recentLimit).toList(),
  );
}
