import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:ritma/activity/data/models/track_point.dart';
import 'package:ritma/activity/service/location_tracking_service.dart';

/// geolocator'ın statik API'sini taklit eden platform fake'i.
///
/// `GeolocatorPlatform.instance`'a atanır; yalnızca servisin kullandığı
/// metotlar override edilir (diğerleri `UnimplementedError` fırlatır).
class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  LocationPermission permission = LocationPermission.denied;
  LocationPermission requestedPermission = LocationPermission.denied;
  bool serviceEnabled = true;

  final StreamController<Position> positions =
      StreamController<Position>.broadcast();
  LocationSettings? lastSettings;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => requestedPermission;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    lastSettings = locationSettings;
    return positions.stream;
  }
}

Position _position({
  double lat = 41.0,
  double lng = 29.0,
  double accuracy = 0,
  double altitude = 0,
  DateTime? timestamp,
}) {
  return Position(
    latitude: lat,
    longitude: lng,
    timestamp: timestamp ?? DateTime(2026, 8, 13, 7, 0),
    accuracy: accuracy,
    altitude: altitude,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

void main() {
  late _FakeGeolocatorPlatform fakePlatform;
  late GeolocatorLocationTrackingService service;

  setUp(() {
    fakePlatform = _FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = fakePlatform;
    service = GeolocatorLocationTrackingService();
  });

  tearDown(() async {
    await fakePlatform.positions.close();
  });

  group('GeolocatorLocationTrackingService', () {
    test(
      'isPermissionGranted yalnızca whileInUse/always için true döner',
      () async {
        fakePlatform.permission = LocationPermission.whileInUse;
        expect(await service.isPermissionGranted(), isTrue);

        fakePlatform.permission = LocationPermission.always;
        expect(await service.isPermissionGranted(), isTrue);

        for (final denied in [
          LocationPermission.denied,
          LocationPermission.deniedForever,
          LocationPermission.unableToDetermine,
        ]) {
          fakePlatform.permission = denied;
          expect(await service.isPermissionGranted(), isFalse);
        }
      },
    );

    test('requestPermission sonucu izin durumuna göre döner', () async {
      fakePlatform.requestedPermission = LocationPermission.whileInUse;
      expect(await service.requestPermission(), isTrue);

      fakePlatform.requestedPermission = LocationPermission.always;
      expect(await service.requestPermission(), isTrue);

      fakePlatform.requestedPermission = LocationPermission.denied;
      expect(await service.requestPermission(), isFalse);

      fakePlatform.requestedPermission = LocationPermission.deniedForever;
      expect(await service.requestPermission(), isFalse);
    });

    test('isLocationServiceEnabled platform durumunu yansıtır', () async {
      fakePlatform.serviceEnabled = false;
      expect(await service.isLocationServiceEnabled(), isFalse);

      fakePlatform.serviceEnabled = true;
      expect(await service.isLocationServiceEnabled(), isTrue);
    });

    test(
      'positionStream akışa accuracy ve minimum mesafe filtresini taşır',
      () {
        service.positionStream(
          accuracy: LocationAccuracy.best,
          minimumDistanceMeters: 10,
        );
        expect(fakePlatform.lastSettings, isNotNull);
        expect(fakePlatform.lastSettings!.accuracy, LocationAccuracy.best);
        expect(fakePlatform.lastSettings!.distanceFilter, 10);
      },
    );

    test(
      'positionStream geolocator Position örneklerini TrackPoint eşler',
      () async {
        final stream = service.positionStream();
        final received = <TrackPoint>[];
        final subscription = stream.listen(received.add);

        final ts = DateTime(2026, 8, 13, 7, 5);
        fakePlatform.positions.add(
          _position(
            lat: 41.5,
            lng: 28.9,
            accuracy: 12,
            altitude: 45,
            timestamp: ts,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(received, hasLength(1));
        expect(received.single.latitude, 41.5);
        expect(received.single.longitude, 28.9);
        expect(received.single.accuracyMeters, 12);
        expect(received.single.altitudeMeters, 45);
        expect(received.single.timestamp, ts.toLocal());

        await subscription.cancel();
      },
    );

    test(
      'positionStream sıfır accuracy/altitude değerlerini null olarak bırakır',
      () async {
        final stream = service.positionStream();
        final received = <TrackPoint>[];
        final subscription = stream.listen(received.add);

        fakePlatform.positions.add(_position());
        await Future<void>.delayed(Duration.zero);

        expect(received.single.accuracyMeters, isNull);
        expect(received.single.altitudeMeters, isNull);

        await subscription.cancel();
      },
    );
  });
}
