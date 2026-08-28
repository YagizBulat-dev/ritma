import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/bloc/activity_cubit.dart';
import 'package:ritma/activity/bloc/activity_state.dart';
import 'package:ritma/activity/data/activity_reader.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/activity/presentation/screens/activity_detail_screen.dart';
import 'package:ritma/activity/presentation/screens/activity_list_screen.dart';

class FakeActivityReader implements ActivityReader {
  final StreamController<List<ActivityRecord>> controller =
      StreamController<List<ActivityRecord>>.broadcast();
  List<ActivityRecord> fetchResult = [];
  bool failFetch = false;

  @override
  Stream<List<ActivityRecord>> watchActivities() => controller.stream;

  @override
  Future<List<ActivityRecord>> fetchActivities({
    DateTime? from,
    DateTime? to,
  }) async {
    if (failFetch) throw Exception('fetch failed');
    return fetchResult;
  }
}

ActivityRecord _record(
  String id,
  ActivityType type, {
  DateTime? startedAt,
  double meters = 5000,
}) {
  final start = startedAt ?? DateTime(2026, 8, 13, 7, 0);
  return ActivityRecord(
    id: id,
    userId: 'u1',
    type: type,
    title: '$id aktivitesi',
    startedAt: start,
    duration: const Duration(minutes: 30),
    distanceMeters: meters,
    avgSpeedKmh: 10,
    calories: 360,
    createdAt: start,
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

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: const ActivityListScreen(),
        ),
      ),
    );
  }

  /// Akıştan kayıt yayınlayıp cubit'in işlemesini bekler.
  Future<void> feed(WidgetTester tester, List<ActivityRecord> records) async {
    cubit.watch();
    reader.controller.add(records);
    await tester.pump();
    await tester.pump();
  }

  group('ActivityListScreen', () {
    testWidgets('loading durumu gösterilir', (tester) async {
      await pumpScreen(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('kayıtlar listelenir ve tür filtresi çalışır', (tester) async {
      await pumpScreen(tester);
      await feed(tester, [
        _record('a1', ActivityType.run),
        _record('a2', ActivityType.walk),
        _record('a3', ActivityType.bike),
      ]);

      expect(find.text('Aktiviteler'), findsOneWidget);
      expect(find.text('a1 aktivitesi'), findsOneWidget);
      expect(find.text('a2 aktivitesi'), findsOneWidget);
      expect(find.text('a3 aktivitesi'), findsOneWidget);
      expect(find.text('Tümü'), findsOneWidget);
      expect(find.text('Koşu'), findsOneWidget);

      // Koşu filtresine geç.
      await tester.tap(find.text('Koşu'));
      await tester.pump();

      final state = cubit.state as ActivityLoaded;
      expect(state.filter, ActivityTypeFilter.run);
      expect(state.visible, hasLength(1));
      expect(find.text('a1 aktivitesi'), findsOneWidget);
      expect(find.text('a2 aktivitesi'), findsNothing);
    });

    testWidgets('filtre sonucu boşsa boş durum gösterilir', (tester) async {
      await pumpScreen(tester);
      await feed(tester, [_record('a1', ActivityType.walk)]);

      await tester.tap(find.text('Bisiklet'));
      await tester.pump();

      expect(find.text('Burada aktivite yok'), findsOneWidget);
      expect(find.text('Hızlı Başlat'), findsOneWidget);
    });

    testWidgets('satıra dokununca detay ekranı açılır', (tester) async {
      await pumpScreen(tester);
      await feed(tester, [_record('a1', ActivityType.run)]);

      await tester.tap(find.text('a1 aktivitesi'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(ActivityDetailScreen), findsOneWidget);
    });

    testWidgets('hata durumu mesaj ve tekrar dene gösterir', (tester) async {
      await pumpScreen(tester);
      cubit.watch();
      reader.controller.addError(Exception('boom'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Aktiviteler yüklenemedi.'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsOneWidget);

      // "Tekrar dene" yüklü listeye döner.
      reader.fetchResult = [_record('r1', ActivityType.run)];
      await tester.tap(find.text('Tekrar dene'));
      await tester.pump();
      await tester.pump();

      expect(find.text('r1 aktivitesi'), findsOneWidget);
    });
  });
}
