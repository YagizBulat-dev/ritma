import 'package:equatable/equatable.dart';

/// Bir takvim gününe ait aktivite toplamı (günlük özet satırı).
class DailyActivityAggregate extends Equatable {
  const DailyActivityAggregate({
    required this.dayKey,
    required this.activityCount,
    required this.distanceMeters,
    required this.duration,
    required this.calories,
  });

  /// Hiç aktivitesi olmayan gün temsili (tüm değerler sıfır).
  const DailyActivityAggregate.empty(this.dayKey)
    : activityCount = 0,
      distanceMeters = 0,
      duration = Duration.zero,
      calories = 0;

  /// `yyyy-MM-dd` biçiminde yerel saat gün anahtarı (bkz. `dateKey`).
  final String dayKey;

  /// O güne ait aktivite sayısı.
  final int activityCount;

  /// O güne ait toplam mesafe (metre).
  final double distanceMeters;

  /// O güne ait toplam süre.
  final Duration duration;

  /// O güne ait toplam kalori.
  final double calories;

  @override
  List<Object?> get props => [
    dayKey,
    activityCount,
    distanceMeters,
    duration,
    calories,
  ];
}
