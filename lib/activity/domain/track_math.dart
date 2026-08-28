/// Rota (nokta listesi) seviyesindeki saf hesaplamalar.
///
/// Alt seviye hesaplayıcılar (`distance_calculator`, `duration_calculator`)
/// model-bağımsız saf fonksiyonlardır; bu modül yalnızca `TrackPoint`
/// listelerine uyarlayan ince bir katmandır.
library;

import '../../metrics/calculators/distance_calculator.dart';
import '../../metrics/calculators/duration_calculator.dart';
import '../data/models/track_point.dart';

/// İki nokta arasındaki haversine mesafesi (metre). Simetriktir:
/// d(a,b) == d(b,a).
double haversineDistanceMetersBetween(TrackPoint a, TrackPoint b) {
  return haversineDistanceMeters(
    lat1: a.latitude,
    lon1: a.longitude,
    lat2: b.latitude,
    lon2: b.longitude,
  );
}

/// [points] üzerindeki ardışık noktalar arası haversine mesafelerinin
/// toplamı (metre). Boş ya da tek nokta listesi 0.0 döner.
double totalRouteDistanceMeters(List<TrackPoint> points) {
  if (points.length < 2) return 0.0;
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += haversineDistanceMetersBetween(points[i - 1], points[i]);
  }
  return total;
}

/// Rota üzerindeki ilk ve son nokta arası süre. Yeterli nokta yoksa sıfır.
Duration trackDuration(List<TrackPoint> points) {
  if (points.length < 2) return Duration.zero;
  return durationBetween(points.first.timestamp, points.last.timestamp);
}
