import 'package:geolocator/geolocator.dart';

import '../data/models/track_point.dart';

/// GPS konum takibinin soyut yüzeyi.
///
/// [RecordingCubit] platformdan bağımsız kalması için yalnızca bu arayüze
/// bağımlıdır; üretimde [GeolocatorLocationTrackingService], testlerde ise
/// fake gerçeklenir. Arayüzün her metodu küçük ve "kuru"dur, böylece cubit
/// içine doğrudan platform çağrısı gömülmez (dependency injection).
abstract interface class LocationTrackingService {
  /// Konum izni şu anda verilmiş mi? (iOS `whileInUse` / `always`).
  Future<bool> isPermissionGranted();

  /// Konum izni ister; sonuç iznin verilip verilmediğidir.
  Future<bool> requestPermission();

  /// Cihazda konum servisleri (GPS) açık mı?
  Future<bool> isLocationServiceEnabled();

  /// Ön plan (foreground) konum akışı.
  ///
  /// [accuracy] hassasiyeti ve [minimumDistanceMeters] minimum yatay hareket
  /// filtresi geolocator `LocationSettings`'ine taşınır; her `Position`
  /// bir [TrackPoint]'e dönüştürülür. Arka plan (background) sürekli GPS
  /// ve background service bu MVP fazının kapsamı dışındadır.
  Stream<TrackPoint> positionStream({
    LocationAccuracy accuracy = LocationAccuracy.high,
    int minimumDistanceMeters = 5,
  });
}

/// geolocator tabanlı gerçek [LocationTrackingService] implementasyonu.
///
/// Yalnızca `geolocator` statik API'sini çağırır; akış, platformun
/// `getPositionStream`'inden [TrackPoint]'e map edilir. Kayıt süresince
/// abonelik cubit tarafından yönetilir (pause/stop'ta iptal edilir).
class GeolocatorLocationTrackingService implements LocationTrackingService {
  const GeolocatorLocationTrackingService();

  @override
  Future<bool> isPermissionGranted() async {
    final permission = await Geolocator.checkPermission();
    return _isGranted(permission);
  }

  @override
  Future<bool> requestPermission() async {
    final permission = await Geolocator.requestPermission();
    return _isGranted(permission);
  }

  @override
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Stream<TrackPoint> positionStream({
    LocationAccuracy accuracy = LocationAccuracy.high,
    int minimumDistanceMeters = 5,
  }) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        distanceFilter: minimumDistanceMeters,
      ),
    ).map(_toTrackPoint);
  }

  bool _isGranted(LocationPermission permission) {
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  TrackPoint _toTrackPoint(Position position) {
    return TrackPoint(
      latitude: position.latitude,
      longitude: position.longitude,
      altitudeMeters: position.altitude != 0 ? position.altitude : null,
      accuracyMeters: position.accuracy != 0 ? position.accuracy : null,
      timestamp: position.timestamp.toLocal(),
    );
  }
}
