import 'package:equatable/equatable.dart';

import 'daily_activity_aggregate.dart';

/// Belirli bir aralıktaki (günlük / haftalık / aylık) aktivitelerin özeti.
///
/// `perDay` anahtarları yerel saat `yyyy-MM-dd` gün anahtarlarıdır; `from` ve
/// `to` aralık sınırlarını (uçlar dahil) belirtir.
class ActivitySummary extends Equatable {
  const ActivitySummary({
    required this.from,
    required this.to,
    required this.activityCount,
    required this.totalDistanceMeters,
    required this.totalDuration,
    required this.totalCalories,
    required this.activeDayCount,
    required this.perDay,
  });

  /// Boş özet (hiç aktivite yokken).
  const ActivitySummary.empty({required this.from, required this.to})
    : activityCount = 0,
      totalDistanceMeters = 0,
      totalDuration = Duration.zero,
      totalCalories = 0,
      activeDayCount = 0,
      perDay = const {};

  final DateTime from;
  final DateTime to;

  /// Aralıktaki toplam aktivite sayısı.
  final int activityCount;

  /// Aralıktaki toplam mesafe (metre).
  final double totalDistanceMeters;

  /// Aralıktaki toplam süre.
  final Duration totalDuration;

  /// Aralıktaki toplam kalori.
  final double totalCalories;

  /// En az bir aktivite bulunan takvim günü sayısı.
  final int activeDayCount;

  /// Gün anahtarı -> günlük toplam haritası.
  final Map<String, DailyActivityAggregate> perDay;

  @override
  List<Object?> get props => [
    from,
    to,
    activityCount,
    totalDistanceMeters,
    totalDuration,
    totalCalories,
    activeDayCount,
    perDay,
  ];
}
