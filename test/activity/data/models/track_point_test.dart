import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/track_point.dart';

void main() {
  final timestamp = DateTime(2026, 8, 13, 7, 30, 0);

  group('TrackPoint', () {
    test('Equatable: aynı değerler eşittir, farklılar eşit değildir', () {
      final p1 = TrackPoint(
        latitude: 41.0082,
        longitude: 28.9784,
        timestamp: timestamp,
      );
      final p2 = TrackPoint(
        latitude: 41.0082,
        longitude: 28.9784,
        timestamp: timestamp,
      );
      final p3 = TrackPoint(
        latitude: 41.0082,
        longitude: 28.9785,
        timestamp: timestamp,
      );
      expect(p1, p2);
      expect(p1 == p2, isTrue);
      expect(p1 == p3, isFalse);
      expect(p1.hashCode, p2.hashCode);
    });

    test('toJson kompakt anahtarlar kullanır ve null alanları atlar', () {
      final point = TrackPoint(
        latitude: 41.0,
        longitude: 29.0,
        timestamp: timestamp,
      );
      final json = point.toJson();
      expect(json['lat'], 41.0);
      expect(json['lng'], 29.0);
      expect(json.containsKey('alt'), isFalse);
      expect(json.containsKey('acc'), isFalse);
      expect(json['ts'], isA<Timestamp>());
      expect((json['ts'] as Timestamp).toDate(), timestamp);
    });

    test('toJson opsiyonel alanları (alt/acc) yazar', () {
      final point = TrackPoint(
        latitude: 41.0,
        longitude: 29.0,
        altitudeMeters: 120.5,
        accuracyMeters: 3.2,
        timestamp: timestamp,
      );
      final json = point.toJson();
      expect(json['alt'], 120.5);
      expect(json['acc'], 3.2);
    });

    test('fromJson toJson ile yuvarlak çevrim yapar', () {
      final point = TrackPoint(
        latitude: 41.0082,
        longitude: 28.9784,
        altitudeMeters: 120.5,
        accuracyMeters: 3.2,
        timestamp: timestamp,
      );
      final decoded = TrackPoint.fromJson(point.toJson());
      expect(decoded, point);
    });

    test('fromJson opsiyonel alanları null okur', () {
      final decoded = TrackPoint.fromJson({
        'lat': 41.0,
        'lng': 29.0,
        'ts': Timestamp.fromDate(timestamp),
      });
      expect(decoded.altitudeMeters, isNull);
      expect(decoded.accuracyMeters, isNull);
      expect(decoded.timestamp, timestamp);
    });

    test('fromJson DateTime kaynağını da kabul eder', () {
      final decoded = TrackPoint.fromJson({
        'lat': 41.0,
        'lng': 29.0,
        'ts': timestamp,
      });
      expect(decoded.timestamp, timestamp);
    });
  });
}
