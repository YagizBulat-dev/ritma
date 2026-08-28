import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/track_point.dart';
import 'package:ritma/activity/presentation/widgets/activity_map_view.dart';

TrackPoint _point(double lat, double lng, {DateTime? ts}) => TrackPoint(
  latitude: lat,
  longitude: lng,
  timestamp: ts ?? DateTime(2026, 8, 13, 7, 0),
);

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Center(child: SizedBox(width: 320, height: 300, child: child)),
    ),
  );
}

void main() {
  testWidgets('boş rota: crash üretmez ve yer tutucu mesaj gösterir', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const ActivityMapView(points: [])));

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Rota verisi yok'), findsOneWidget);
    // Polyline yalnızca en az 2 nokta varsa çizilir.
    expect(find.byType(PolylineLayer), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tek nokta: polyline çizilmez ama harita güvenle render edilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(ActivityMapView(points: [_point(41.0, 29.0)])),
    );

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(PolylineLayer), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('çok nokta: polyline ve marker katmanları çizilir', (
    tester,
  ) async {
    final base = DateTime(2026, 8, 13, 7, 0);
    await tester.pumpWidget(
      _wrap(
        ActivityMapView(
          points: [
            _point(41.0, 29.0, ts: base),
            _point(41.001, 29.0, ts: base.add(const Duration(seconds: 30))),
            _point(41.002, 29.001, ts: base.add(const Duration(seconds: 60))),
          ],
          showStartEndMarkers: true,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(PolylineLayer), findsOneWidget);
    expect(find.byType(MarkerLayer), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('showCurrentMarker son nokta için marker katmanı ekler', (
    tester,
  ) async {
    final base = DateTime(2026, 8, 13, 7, 0);
    await tester.pumpWidget(
      _wrap(
        ActivityMapView(
          points: [
            _point(41.0, 29.0, ts: base),
            _point(41.001, 29.0, ts: base.add(const Duration(seconds: 30))),
          ],
          fitMode: ActivityMapFitMode.followLast,
          showCurrentMarker: true,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(MarkerLayer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fitMode none iken otomatik kamera hareketi olmaz', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        ActivityMapView(
          points: [_point(41.0, 29.0), _point(41.001, 29.0)],
          fitMode: ActivityMapFitMode.none,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(PolylineLayer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
