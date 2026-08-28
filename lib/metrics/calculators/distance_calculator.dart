/// Haversine mesafe hesabı (büyük daire), saf fonksiyonlar.
library;

import 'dart:math';

/// Dünya yarıçapı (metre).
const double earthRadiusMeters = 6371000.0;

/// İki koordinat arasındaki haversine mesafesi (metre).
///
/// Saf fonksiyon; GPS gürültüsü, yükseklik ve yol ağları hesaba katılmaz.
double haversineDistanceMeters({
  required double lat1,
  required double lon1,
  required double lat2,
  required double lon2,
}) {
  final dLat = _toRadians(lat2 - lat1);
  final dLon = _toRadians(lon2 - lon1);
  final a =
      pow(sin(dLat / 2), 2) +
      cos(_toRadians(lat1)) * cos(_toRadians(lat2)) * pow(sin(dLon / 2), 2);
  final c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return earthRadiusMeters * c;
}

double _toRadians(double degrees) => degrees * (pi / 180);
