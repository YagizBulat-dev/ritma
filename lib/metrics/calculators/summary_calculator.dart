/// Haftalık / aylık aktivite özeti hesaplamaları, saf fonksiyonlar.
library;

import '../../activity/data/models/activity_record.dart';
import '../../core/utils/date_utils.dart';
import '../models/activity_summary.dart';
import '../models/daily_activity_aggregate.dart';

/// Aktiviteleri aralık bazında toplar.
///
/// Gün anahtarları `dateKey` kullanır (yerel saat, `yyyy-MM-dd`). [from]/[to]
/// verilirse `startedAt`'i o takvim günlerinde (uç günler dahil) olan
/// aktiviteler toplanır; verilmezse kayıtların en erken/en geç başlangıç
/// günü sınır alınır.
ActivitySummary calculateActivitySummary(
  List<ActivityRecord> records, {
  DateTime? from,
  DateTime? to,
}) {
  var count = 0;
  var distance = 0.0;
  var duration = Duration.zero;
  var calories = 0.0;
  final perDay = <String, _Accumulator>{};

  for (final record in records) {
    final day = startOfDay(record.startedAt);
    if (from != null && day.isBefore(startOfDay(from))) continue;
    if (to != null && day.isAfter(startOfDay(to))) continue;
    count++;
    distance += record.distanceMeters;
    duration += record.duration;
    calories += record.calories;
    final key = dateKey(record.startedAt);
    final acc = perDay.putIfAbsent(key, _Accumulator.new);
    acc.count++;
    acc.distance += record.distanceMeters;
    acc.duration += record.duration;
    acc.calories += record.calories;
  }

  return ActivitySummary(
    from: from ?? _minStart(records),
    to: to ?? _maxStart(records),
    activityCount: count,
    totalDistanceMeters: distance,
    totalDuration: duration,
    totalCalories: calories,
    activeDayCount: perDay.length,
    perDay: {
      for (final entry in perDay.entries)
        entry.key: DailyActivityAggregate(
          dayKey: entry.key,
          activityCount: entry.value.count,
          distanceMeters: entry.value.distance,
          duration: entry.value.duration,
          calories: entry.value.calories,
        ),
    },
  );
}

/// [referenceDate] dahil son 7 günün yuvarlanan özeti
/// (referenceDate-6 .. referenceDate).
ActivitySummary calculateWeeklySummary(
  List<ActivityRecord> records, {
  required DateTime referenceDate,
}) {
  final ref = startOfDay(referenceDate);
  final from = DateTime(ref.year, ref.month, ref.day - 6);
  return calculateActivitySummary(records, from: from, to: ref);
}

/// [referenceDate]'in bulunduğu takvim ayının özeti (1'i .. son günü).
ActivitySummary calculateMonthlySummary(
  List<ActivityRecord> records, {
  required DateTime referenceDate,
}) {
  final ref = startOfDay(referenceDate);
  final from = DateTime(ref.year, ref.month, 1);
  final to = DateTime(ref.year, ref.month + 1, 0);
  return calculateActivitySummary(records, from: from, to: to);
}

DateTime _minStart(List<ActivityRecord> records) {
  if (records.isEmpty) return DateTime(1970);
  var min = records.first.startedAt;
  for (final record in records) {
    if (record.startedAt.isBefore(min)) min = record.startedAt;
  }
  return min;
}

DateTime _maxStart(List<ActivityRecord> records) {
  if (records.isEmpty) return DateTime(1970);
  var max = records.first.startedAt;
  for (final record in records) {
    if (record.startedAt.isAfter(max)) max = record.startedAt;
  }
  return max;
}

class _Accumulator {
  int count = 0;
  double distance = 0;
  Duration duration = Duration.zero;
  double calories = 0;
}
