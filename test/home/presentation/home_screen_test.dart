import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/bloc/activity_cubit.dart';
import 'package:ritma/activity/data/activity_reader.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/home/presentation/screens/home_screen.dart';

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

/// Kayıt zamanlarını test anındaki gerçek "bugün"e göre üretir
/// (ana sayfa özeti `DateTime.now()` ile hesaplanır).
ActivityRecord _record(String id, ActivityType type, {int daysAgo = 0}) {
  final now = DateTime.now();
  final day = DateTime(now.year, now.month, now.day - daysAgo);
  final startedAt = day.add(const Duration(hours: 7));
  return ActivityRecord(
    id: id,
    userId: 'u1',
    type: type,
    title: '$id başlık',
    startedAt: startedAt,
    duration: const Duration(minutes: 30),
    distanceMeters: 5000,
    avgSpeedKmh: 10,
    calories: 360,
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

  Future<void> pumpHome(
    WidgetTester tester,
    List<ActivityRecord> records,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(value: cubit, child: const HomeScreen()),
      ),
    );
    cubit.watch();
    reader.controller.add(records);
    await tester.pump();
    await tester.pump();
  }

  group('HomeScreen', () {
    testWidgets('loading durumu gösterilir', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(value: cubit, child: const HomeScreen()),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets(
      'ritim skoru, bugün durumu, özet ve son aktiviteler gösterilir',
      (tester) async {
        await pumpHome(tester, [
          _record('r1', ActivityType.run),
          _record('r2', ActivityType.walk, daysAgo: 1),
        ]);

        expect(find.text('Ana Sayfa'), findsOneWidget);
        expect(find.text('Ritim Skoru'), findsOneWidget);
        expect(find.text('Bugün'), findsOneWidget);
        expect(find.text('Son 7 gün'), findsOneWidget);
        expect(find.text('Bu ay'), findsOneWidget);
        expect(find.text('Toplam'), findsOneWidget);
        expect(find.text('Son Aktiviteler'), findsOneWidget);
        expect(find.text('r1 başlık'), findsOneWidget);
        expect(find.text('r2 başlık'), findsOneWidget);
        expect(find.text('Hızlı Başlat'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('bugün aktivite yoksa teşvik edici durum gösterilir '
        '(olumsuz dil kullanılmaz)', (tester) async {
      await pumpHome(tester, []);

      expect(find.text('Bugün henüz aktivite yok'), findsOneWidget);
      expect(find.textContaining('ritim katabilirsin'), findsOneWidget);
      expect(find.text('Henüz aktivite yok'), findsOneWidget);

      // Olumsuz / suçlayıcı kavramlar hiçbir yerde görünmemeli.
      expect(find.textContaining('kaçır', findRichText: true), findsNothing);
      expect(find.textContaining('streak', findRichText: true), findsNothing);
      expect(
        find.textContaining('ara verildi', findRichText: true),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('hızlı başlatma alt sayfası tür seçenekleriyle açılır', (
      tester,
    ) async {
      await pumpHome(tester, []);

      await tester.tap(find.text('Hızlı Başlat'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Hangi aktiviteyi kaydetmek istersin?'), findsOneWidget);
      expect(find.text('Koşu'), findsOneWidget);
      expect(find.text('Yürüyüş'), findsOneWidget);
      expect(find.text('Bisiklet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hata durumu mesaj ve tekrar dene gösterir', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(value: cubit, child: const HomeScreen()),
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
