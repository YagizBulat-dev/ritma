import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// GPS konum örneği (rota noktası).
///
/// Rota noktaları aktivite dokümanına **gömülü liste** olarak saklanır
/// (bkz. `ActivityRecord.points`). Firestore iç içe dizi desteklemediği
/// için her nokta Firestore'da bir map olarak serileştirilir.
class TrackPoint extends Equatable {
  const TrackPoint({
    required this.latitude,
    required this.longitude,
    this.altitudeMeters,
    this.accuracyMeters,
    required this.timestamp,
  });

  /// WGS84 enlem (derece).
  final double latitude;

  /// WGS84 boylam (derece).
  final double longitude;

  /// Deniz seviyesinden yükseklik (metre, opsiyonel).
  final double? altitudeMeters;

  /// GPS yatay doğruluk (metre, opsiyonel).
  final double? accuracyMeters;

  /// Bu noktanın alındığı an.
  final DateTime timestamp;

  /// Firestore'a yazılabilir kompakt map. Doküman boyutunu düşük tutmak için
  /// kısa anahtarlar kullanılır; null olan opsiyonel alanlar yazılmaz.
  Map<String, dynamic> toJson() => {
    'lat': latitude,
    'lng': longitude,
    if (altitudeMeters != null) 'alt': altitudeMeters,
    if (accuracyMeters != null) 'acc': accuracyMeters,
    'ts': Timestamp.fromDate(timestamp),
  };

  factory TrackPoint.fromJson(Map<String, dynamic> json) {
    return TrackPoint(
      latitude: (json['lat'] as num).toDouble(),
      longitude: (json['lng'] as num).toDouble(),
      altitudeMeters: (json['alt'] as num?)?.toDouble(),
      accuracyMeters: (json['acc'] as num?)?.toDouble(),
      timestamp: _toDateTime(json['ts']) ?? DateTime.now(),
    );
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  @override
  List<Object?> get props => [
    latitude,
    longitude,
    altitudeMeters,
    accuracyMeters,
    timestamp,
  ];
}
