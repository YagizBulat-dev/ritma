import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../../../metrics/calculators/calorie_calculator.dart';
import '../../../metrics/calculators/pace_calculator.dart';
import '../../../metrics/calculators/speed_calculator.dart';
import '../../domain/track_math.dart';
import 'activity_type.dart';
import 'track_point.dart';

/// Kaydedilmiş bir outdoor aktivitesi (koşu / yürüyüş / bisiklet).
///
/// # Veri tasarımı — rota noktaları
/// Firestore yolu: `activities/{id}` (user-scoped, `userId` filtresi).
/// Rota noktaları ([points]) aktivite dokümanına **gömülü liste** olarak
/// yazılır. Alternatif `activities/{id}/points` alt koleksiyonu tasarımı
/// tek sorguyla okumayı ve upsert'ı zorlaştırdığı için tercih edilmedi;
/// gömülü tasarım basitlik ve hız sağlar.
///
/// Firestore doküman sınırı 1 MiB'dır. Her nokta kompakt bir map
/// (~60-90 bayt) olduğundan [kMaxEmbeddedPoints] (1000) nokta güvenle
/// gömülür. Aşım durumunda repository [downsamplePoints] ile eşit adımlı
/// örnekleme yapar ve `pointsSampled` bayrağını set eder (UI "yaklaşık
/// rota" gösterebilir). Bu fazda kontrollü gömülü destek kapsam dışı olan
/// canlı GPS akışı fazına da uygundur.
class ActivityRecord extends Equatable {
  const ActivityRecord({
    required this.id,
    required this.userId,
    required this.type,
    required this.startedAt,
    required this.duration,
    required this.distanceMeters,
    required this.avgSpeedKmh,
    required this.calories,
    this.title,
    this.avgPaceSecondsPerKm,
    this.maxSpeedKmh,
    this.elevationGainMeters,
    this.points = const [],
    this.pointsSampled = false,
    this.note,
    required this.createdAt,
    this.updatedAt,
  });

  /// Gömülü rota listesi için güvenli üst sınır (doküman boyutu kontrolü).
  static const int kMaxEmbeddedPoints = 1000;

  /// Kalori tahmininde kullanılan varsayılan vücut ağırlığı (kg).
  static const double defaultBodyWeightKg = 70.0;

  /// Doküman kimliği (Firestore doküman anahtarı).
  final String id;

  /// Sahip kullanıcı (Firestore `userId` alanı; sorgular bununla izole edilir).
  final String userId;

  final ActivityType type;

  /// Kullanıcı dostu başlık (opsiyonel).
  final String? title;

  /// Aktivitenin başladığı an (timestamp).
  final DateTime startedAt;

  /// Toplam süre.
  final Duration duration;

  /// Toplam mesafe (metre).
  final double distanceMeters;

  /// Ortalama hız (km/sa) — tüm türler için zorunlu metrik.
  final double avgSpeedKmh;

  /// Koşu temposu: kilometre başına saniye (run için; null ise hesaplanamadı).
  final double? avgPaceSecondsPerKm;

  /// MET tabanlı tahmini kalori (kcal).
  final double calories;

  /// Anlık maksimum hız (km/sa, opsiyonel).
  final double? maxSpeedKmh;

  /// Toplam yükselti kazancı (metre, opsiyonel).
  final double? elevationGainMeters;

  /// Rota noktaları (gömülü liste; [kMaxEmbeddedPoints] ile kontrollü).
  final List<TrackPoint> points;

  /// true ise [points] yazım sırasında örneklenmiştir (rota yaklaşıktır).
  final bool pointsSampled;

  /// Serbest not (opsiyonel).
  final String? note;

  final DateTime createdAt;
  final DateTime? updatedAt;

  /// [startedAt] + [duration] ile hesaplanan bitiş anı.
  DateTime get endedAt => startedAt.add(duration);

  factory ActivityRecord.fromJson(Map<String, dynamic> json) {
    return ActivityRecord(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      type: ActivityTypeX.fromKey(json['type'] as String?),
      title: json['title'] as String?,
      startedAt: _toDateTime(json['startedAt']) ?? DateTime.now(),
      duration: Duration(
        seconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      ),
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
      avgSpeedKmh: (json['avgSpeedKmh'] as num?)?.toDouble() ?? 0,
      avgPaceSecondsPerKm: (json['avgPaceSecondsPerKm'] as num?)?.toDouble(),
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      maxSpeedKmh: (json['maxSpeedKmh'] as num?)?.toDouble(),
      elevationGainMeters: (json['elevationGainMeters'] as num?)?.toDouble(),
      points:
          (json['points'] as List?)
              ?.map((e) => TrackPoint.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      pointsSampled: json['pointsSampled'] as bool? ?? false,
      note: json['note'] as String?,
      createdAt: _toDateTime(json['createdAt']) ?? DateTime.now(),
      updatedAt: _toDateTime(json['updatedAt']),
    );
  }

  /// Firestore'a yazılabilir map. `id` dahil edilmez (doküman anahtarıdır);
  /// okuma tarafında `fromJson`'a `{'id': doc.id}` eklenerek geri yüklenir.
  Map<String, dynamic> toJson() => {
    'userId': userId,
    'type': type.key,
    if (title != null && title!.trim().isNotEmpty) 'title': title!.trim(),
    'startedAt': Timestamp.fromDate(startedAt),
    'durationSeconds': duration.inSeconds,
    'distanceMeters': distanceMeters,
    'avgSpeedKmh': avgSpeedKmh,
    if (avgPaceSecondsPerKm != null) 'avgPaceSecondsPerKm': avgPaceSecondsPerKm,
    'calories': calories,
    if (maxSpeedKmh != null) 'maxSpeedKmh': maxSpeedKmh,
    if (elevationGainMeters != null) 'elevationGainMeters': elevationGainMeters,
    'points': points.map((p) => p.toJson()).toList(),
    if (pointsSampled) 'pointsSampled': true,
    if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
    'createdAt': Timestamp.fromDate(createdAt),
    if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
  };

  /// Rota noktalarından zorunlu metrikleri hesaplayarak bir kayıt üretir:
  /// haversine mesafe toplamı, ilk-son nokta süresi, ortalama hız, koşu
  /// temposu ve MET tabanlı tahmini kalori.
  factory ActivityRecord.computed({
    required String id,
    required String userId,
    required ActivityType type,
    required DateTime startedAt,
    List<TrackPoint> points = const [],
    double bodyWeightKg = defaultBodyWeightKg,
    String? title,
    String? note,
    double? maxSpeedKmh,
    double? elevationGainMeters,
  }) {
    final distance = totalRouteDistanceMeters(points);
    final duration = trackDuration(points);
    final speed = averageSpeedKmh(distanceMeters: distance, duration: duration);
    final pace = runPaceSecondsPerKm(
      distanceMeters: distance,
      duration: duration,
    );
    final calories = estimatedCaloriesForType(
      type: type,
      bodyWeightKg: bodyWeightKg,
      duration: duration,
    );
    final now = DateTime.now();
    return ActivityRecord(
      id: id,
      userId: userId,
      type: type,
      title: title,
      startedAt: startedAt,
      duration: duration,
      distanceMeters: distance,
      avgSpeedKmh: speed ?? 0,
      avgPaceSecondsPerKm: pace,
      calories: calories,
      maxSpeedKmh: maxSpeedKmh,
      elevationGainMeters: elevationGainMeters,
      points: points,
      note: note,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// [points]'i en fazla [max] noktaya, uç noktalar korunarak eşit adımlı
  /// örnekleme (uniform stride downsampling) ile indirger.
  ///
  /// Firestore doküman boyutu sınırına güvenli kalmak için kullanılır;
  /// boş liste ve sınır altı liste aynen döner, tek nokta korunur.
  static List<TrackPoint> downsamplePoints(
    List<TrackPoint> points, {
    int max = kMaxEmbeddedPoints,
  }) {
    if (points.isEmpty || points.length <= max) return List.of(points);
    if (max <= 0) return const [];
    if (max == 1) return [points.first];
    final result = <TrackPoint>[];
    final stride = (points.length - 1) / (max - 1);
    for (var i = 0; i < max; i++) {
      var index = (i * stride).round();
      if (index >= points.length) index = points.length - 1;
      result.add(points[index]);
    }
    // Uç noktalar her zaman korunur.
    result[0] = points.first;
    result[result.length - 1] = points.last;
    return result;
  }

  ActivityRecord copyWith({
    String? title,
    ActivityType? type,
    DateTime? startedAt,
    Duration? duration,
    double? distanceMeters,
    double? avgSpeedKmh,
    double? avgPaceSecondsPerKm,
    double? calories,
    double? maxSpeedKmh,
    double? elevationGainMeters,
    List<TrackPoint>? points,
    bool? pointsSampled,
    String? note,
    DateTime? updatedAt,
    bool clearTitle = false,
    bool clearNote = false,
  }) {
    return ActivityRecord(
      id: id,
      userId: userId,
      type: type ?? this.type,
      title: clearTitle ? null : title ?? this.title,
      startedAt: startedAt ?? this.startedAt,
      duration: duration ?? this.duration,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      avgSpeedKmh: avgSpeedKmh ?? this.avgSpeedKmh,
      avgPaceSecondsPerKm: avgPaceSecondsPerKm ?? this.avgPaceSecondsPerKm,
      calories: calories ?? this.calories,
      maxSpeedKmh: maxSpeedKmh ?? this.maxSpeedKmh,
      elevationGainMeters: elevationGainMeters ?? this.elevationGainMeters,
      points: points ?? this.points,
      pointsSampled: pointsSampled ?? this.pointsSampled,
      note: clearNote ? null : note ?? this.note,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  @override
  List<Object?> get props => [
    id,
    userId,
    type,
    title,
    startedAt,
    duration,
    distanceMeters,
    avgSpeedKmh,
    avgPaceSecondsPerKm,
    calories,
    maxSpeedKmh,
    elevationGainMeters,
    points,
    pointsSampled,
    note,
    createdAt,
    updatedAt,
  ];
}
