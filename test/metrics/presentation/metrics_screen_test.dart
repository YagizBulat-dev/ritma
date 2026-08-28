import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/bloc/activity_cubit.dart';
import 'package:ritma/activity/data/activity_reader.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/metrics/presentation/screens/metrics_screen.dart';

class FakeActivityReader implements ActivityReader {
  final StreamController<List<ActivityRecord>> controller =
      StreamController<List<ActivityRecord>>.broadcast();

  @override
  Stream<List<ActivityRecord>> watchActivities() => controller.stream;

  @override
  Future<List<ActivityRecord>> fetchActivities({
    DateTime? from,
    DateTime? to,
  }) async {
    return const [];
  }
}

ActivityRecord _record(
  String id,
  ActivityType type, {
  int daysAgo = 0,
  double meters = 5000,
}) {
  final now = DateTime.now();
  final day = DateTime(now.year, now.month, now.day - daysAgo);
  final startedAt = day.add(const Duration(hours: 8));
  return ActivityRecord(
    id: id,
    userId: 'u1',
    type: type,
    title: '$id başlık',
    startedAt: startedAt,
    duration: const Duration(minutes: 40),
    distanceMeters: meters,
    avgSpeedKmh: 10,
    calories: 400,
    createdAt: startedAt,
  );
}

void main() {
  late FakeActivityReader reader;
  late ActivityCubit cubit;

  setUp(() {
    reader = FakeActivityReader();
    cubit = ActivityCubit(reader);
  });

  tearDown(() async {
    await cubit.close();
    await reader.controller.close();
  });

  Future<void> pumpMetrics(
    WidgetTester tester,
    List<ActivityRecord> records,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(value: cubit, child: const MetricsScreen()),
      ),
    );
    cubit.watch();
    reader.controller.add(records);
    await tester.pump();
    await tester.pump();
  }

  group('MetricsScreen', () {
    testWidgets('haftalık görünüm özet ve tür bazlı bölümü gösterir', (
      tester,
    ) async {
      await pumpMetrics(tester, [
        _record('r1', ActivityType.run, daysAgo: 0, meters: 6000),
        _record('w1', ActivityType.walk, daysAgo: 1, meters: 2000),
        _record('b1', ActivityType.bike, daysAgo: 2, meters: 15000),
      ]);

      expect(find.text('Metrikler'), findsOneWidget);
      expect(find.text('Haftalık'), findsOneWidget);
      expect(find.text('Aylık'), findsOneWidget);

      // Üst özet: aktivite sayısı, mesafe, süre.
      expect(find.text('AKTİVİTE'), findsOneWidget);
      expect(find.text('MESAFE'), findsOneWidget);
      expect(find.text('SÜRE'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      // Tür bazlı özet.
      expect(find.text('Tür Bazlı Özet'), findsOneWidget);
      expect(find.text('Koşu'), findsOneWidget);
      expect(find.text('Yürüyüş'), findsOneWidget);
      expect(find.text('Bisiklet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('aylık sekmeye geçince özet güncellenir', (tester) async {
      await pumpMetrics(tester, [
        _record('r1', ActivityType.run, daysAgo: 0),
        _record('r2', ActivityType.run, daysAgo: 1),
      ]);

      await tester.tap(find.text('Aylık'));
      await tester.pump();

      // Aylık görünümde de özet bölümleri yerinde.
      expect(find.text('AKTİVİTE'), findsOneWidget);
      expect(find.text('Günlük Mesafe'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('boş dönemde boş durum gösterilir', (tester) async {
      await pumpMetrics(tester, []);

      expect(find.text('Bu dönemde veri yok'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hata durumu gösterilir', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(value: cubit, child: const MetricsScreen()),
        ),
      );
      cubit.watch();
      reader.controller.addError(Exception('boom'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Aktiviteler yüklenemedi.'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsOneWidget);
    });
  });
}
