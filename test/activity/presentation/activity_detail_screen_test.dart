import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/activity/data/models/track_point.dart';
import 'package:ritma/activity/presentation/screens/activity_detail_screen.dart';

TrackPoint _point(double lat, double lng, {DateTime? ts}) => TrackPoint(
  latitude: lat,
  longitude: lng,
  timestamp: ts ?? DateTime(2026, 8, 13, 7, 0),
);

ActivityRecord _record({List<TrackPoint> points = const []}) {
  return ActivityRecord.computed(
    id: 'a1',
    userId: 'u1',
    type: ActivityType.run,
    startedAt: DateTime(2026, 8, 13, 7, 0),
    points: points,
    note: 'Tempom iyiydi',
  );
}

Widget _wrap(Widget child) => MaterialApp(home: child);

Future<void> pumpDetail(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_wrap(child));
  await tester.pump();
}

void main() {
  testWidgets(
    'rota noktalarıyla harita, markerlar ve metrikler render edilir',
    (tester) async {
      final base = DateTime(2026, 8, 13, 7, 0);
      final record = _record(
        points: [
          _point(41.0, 29.0, ts: base),
          _point(41.001, 29.0, ts: base.add(const Duration(seconds: 30))),
          _point(41.002, 29.001, ts: base.add(const Duration(seconds: 60))),
        ],
      );

      await pumpDetail(tester, ActivityDetailScreen(record: record));

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byType(PolylineLayer), findsOneWidget);
      expect(find.byType(MarkerLayer), findsNWidgets(2));

      // Özet istatistikler
      expect(find.text('SÜRE'), findsOneWidget);
      expect(find.text('MESAFE'), findsOneWidget);
      expect(find.text('TEMPO'), findsOneWidget);
      expect(find.text('KALORİ'), findsOneWidget);

      // Tarih/saat ve not
      expect(
        find.text('13 Ağu 2026 · 07:00'),
        findsNWidgets(2),
      ); // appbar + info
      expect(find.text('NOT'), findsOneWidget);
      expect(find.text('Tempom iyiydi'), findsOneWidget);
      expect(find.text('Tür'), findsOneWidget);
      expect(
        find.text('Koşu'),
        findsNWidgets(2),
      ); // appbar başlık + bilgi kartı
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('boş rota: crash üretmez, yer tutucu ve bilgi kartı gösterilir', (
    tester,
  ) async {
    await pumpDetail(tester, ActivityDetailScreen(record: _record()));

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Bu aktivitenin rota verisi yok'), findsOneWidget);
    expect(find.byType(PolylineLayer), findsNothing);
    expect(find.text('GPS noktası kaydedilmemiş'), findsOneWidget);
    expect(find.text('SÜRE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tek nokta: crash üretmez ve polyline çizilmez', (tester) async {
    await pumpDetail(
      tester,
      ActivityDetailScreen(record: _record(points: [_point(41.0, 29.0)])),
    );

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(PolylineLayer), findsNothing);
    expect(find.byType(MarkerLayer), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pointsSampled ise örnekleme bilgisi gösterilir', (tester) async {
    final base = DateTime(2026, 8, 13, 7, 0);
    final record = ActivityRecord(
      id: 'a1',
      userId: 'u1',
      type: ActivityType.bike,
      startedAt: base,
      duration: const Duration(minutes: 10),
      distanceMeters: 3000,
      avgSpeedKmh: 18,
      calories: 45,
      points: [
        _point(41.0, 29.0, ts: base),
        _point(41.001, 29.0, ts: base.add(const Duration(seconds: 30))),
      ],
      pointsSampled: true,
      createdAt: base,
    );

    await pumpDetail(tester, ActivityDetailScreen(record: record));

    expect(find.textContaining('örneklenerek saklandı'), findsOneWidget);
    expect(find.text('HIZ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
