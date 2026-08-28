/// Tür bazlı özet hesaplayıcısı — saf fonksiyon.
///
/// Haftalık / aylık / tüm zamanlar dilimlerinde her aktivite türünün
/// (koşu / yürüyüş / bisiklet) sayı, mesafe ve süre toplamını üretir.
library;

import '../../activity/data/models/activity_record.dart';
import '../../activity/data/models/activity_type.dart';
import '../../core/utils/date_utils.dart';
import '../models/type_activity_summary.dart';

/// [records]'u tür bazında toplar. [from]/[to] verilirse `startedAt`'i o
/// takvim günlerinde (uçlar dahil) olan aktiviteler dahil edilir.
TypeActivitySummary calculateTypeSummary(
  List<ActivityRecord> records, {
  DateTime? from,
  DateTime? to,
}) {
  final accumulators = <ActivityType, _Accumulator>{};
  for (final record in records) {
    final day = startOfDay(record.startedAt);
    if (from != null && day.isBefore(startOfDay(from))) continue;
    if (to != null && day.isAfter(startOfDay(to))) continue;
    final acc = accumulators.putIfAbsent(record.type, _Accumulator.new);
    acc.count++;
    acc.distance += record.distanceMeters;
    acc.duration += record.duration;
  }
  return TypeActivitySummary(
    entries: {
      for (final entry in accumulators.entries)
        entry.key: TypeActivityAggregate(
          type: entry.key,
          count: entry.value.count,
          distanceMeters: entry.value.distance,
          duration: entry.value.duration,
        ),
    },
  );
}

class _Accumulator {
  int count = 0;
  double distance = 0;
  Duration duration = Duration.zero;
}
