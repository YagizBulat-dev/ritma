/// Chart verisi hesaplayıcısı — saf fonksiyon.
///
/// [ActivitySummary] aralığını gün bazında eşit adımlı seriye çevirir;
/// boş günler 0 ile doldurulur, böylece chart'ta zaman ekseni boşluksuz
/// çizilir.
library;

import 'package:equatable/equatable.dart';

import '../../core/utils/date_utils.dart';
import '../models/activity_summary.dart';

/// Chart'ta tek bir güne denk gelen veri noktası.
class DayMetricPoint extends Equatable {
  const DayMetricPoint({
    required this.date,
    required this.distanceMeters,
    required this.duration,
  });

  final DateTime date;
  final double distanceMeters;
  final Duration duration;

  @override
  List<Object?> get props => [date, distanceMeters, duration];
}

/// [summary]'nin `from..to` aralığındaki her takvim günü için bir
/// [DayMetricPoint] üretir. [days] verilirse seri uzunluğu sınırlanır
/// (varsayılan: from..to arası gün sayısı).
List<DayMetricPoint> buildDaySeries(ActivitySummary summary, {int? days}) {
  final from = startOfDay(summary.from);
  final to = startOfDay(summary.to);
  final span = to.difference(from).inDays + 1;
  final totalDays = days != null && days < span ? days : span;
  final result = <DayMetricPoint>[];
  var day = from;
  for (var i = 0; i < totalDays; i++) {
    final key = dateKey(day);
    final aggregate = summary.perDay[key];
    result.add(
      DayMetricPoint(
        date: day,
        distanceMeters: aggregate?.distanceMeters ?? 0,
        duration: aggregate?.duration ?? Duration.zero,
      ),
    );
    day = addDays(day, 1);
  }
  return result;
}
