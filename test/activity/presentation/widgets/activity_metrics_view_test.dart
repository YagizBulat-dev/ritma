import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/activity/presentation/widgets/activity_metrics_view.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('koşu metrikleri tempo etiketiyle gösterilir', (tester) async {
    await tester.pumpWidget(
      wrap(
        const ActivityMetricsView(
          type: ActivityType.run,
          duration: Duration(seconds: 60),
          distanceMeters: 111.2,
          avgSpeedKmh: 6.67,
          avgPaceSecondsPerKm: 539.6,
          calories: 12.0,
        ),
      ),
    );

    expect(find.text('SÜRE'), findsOneWidget);
    expect(find.text('01:00'), findsOneWidget);
    expect(find.text('MESAFE'), findsOneWidget);
    expect(find.text('111 m'), findsOneWidget);
    expect(find.text('TEMPO'), findsOneWidget);
    expect(find.text('9:00'), findsOneWidget);
    expect(find.text('dk/km'), findsOneWidget);
    expect(find.text('KALORİ'), findsOneWidget);
    expect(find.text('12 kcal'), findsOneWidget);
    // Hız etiketi koşuda gösterilmez.
    expect(find.text('HIZ'), findsNothing);
  });

  testWidgets('yürüyüş/bisiklet metrikleri hız etiketiyle gösterilir', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const ActivityMetricsView(
          type: ActivityType.walk,
          duration: Duration(minutes: 10),
          distanceMeters: 800,
          avgSpeedKmh: 4.8,
          calories: 28.0,
        ),
      ),
    );

    expect(find.text('HIZ'), findsOneWidget);
    expect(find.text('4.8 km/sa'), findsOneWidget);
    expect(find.text('TEMPO'), findsNothing);
  });

  testWidgets('tanımsız tempo ve hız em dash gösterir', (tester) async {
    await tester.pumpWidget(
      wrap(
        const ActivityMetricsView(
          type: ActivityType.run,
          duration: Duration.zero,
          distanceMeters: 0,
          avgSpeedKmh: 0,
          calories: 0,
        ),
      ),
    );

    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('0 m'), findsOneWidget);
    // Koşuda yalnızca tempo tile'ı vardır; tempo tanımsız → tek em dash.
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('max hız > 0 ise ekstra tile gösterilir', (tester) async {
    await tester.pumpWidget(
      wrap(
        const ActivityMetricsView(
          type: ActivityType.bike,
          duration: Duration(minutes: 5),
          distanceMeters: 2000,
          avgSpeedKmh: 24,
          calories: 40,
          maxSpeedKmh: 32.5,
        ),
      ),
    );

    expect(find.text('MAKS HIZ'), findsOneWidget);
    expect(find.text('32.5 km/sa'), findsOneWidget);
  });
}
