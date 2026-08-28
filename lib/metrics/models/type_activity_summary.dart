import 'package:equatable/equatable.dart';

import '../../activity/data/models/activity_type.dart';

/// Tek bir aktivite türüne ait toplam özet.
class TypeActivityAggregate extends Equatable {
  const TypeActivityAggregate({
    required this.type,
    required this.count,
    required this.distanceMeters,
    required this.duration,
  });

  final ActivityType type;

  /// Bu türdeki toplam aktivite sayısı.
  final int count;

  /// Bu türdeki toplam mesafe (metre).
  final double distanceMeters;

  /// Bu türdeki toplam süre.
  final Duration duration;

  @override
  List<Object?> get props => [type, count, distanceMeters, duration];
}

/// Aktivite türlerine göre özetler (haftalık / aylık / tüm zamanlar).
class TypeActivitySummary extends Equatable {
  const TypeActivitySummary({required this.entries});

  /// type -> özet. Yalnızca en az bir aktivitesi olan türler bulunur.
  final Map<ActivityType, TypeActivityAggregate> entries;

  /// Mesafeye göre azalan sıralı liste (chart / satır gösterimi için).
  List<TypeActivityAggregate> get sortedByDistance {
    final list = entries.values.toList()
      ..sort((a, b) => b.distanceMeters.compareTo(a.distanceMeters));
    return list;
  }

  /// Hiç tür özeti yok mu?
  bool get isEmpty => entries.isEmpty;

  @override
  List<Object?> get props => [entries];
}
