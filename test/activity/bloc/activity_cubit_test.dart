import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/bloc/activity_cubit.dart';
import 'package:ritma/activity/bloc/activity_state.dart';
import 'package:ritma/activity/data/activity_reader.dart';
import 'package:ritma/activity/data/activity_store.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';

/// ActivityReader + ActivityStore sınırlarını birden gerçekleyen in-memory
/// double. Hem listeleme (cubit) hem yazma (kayıt akışı) tarafını taklit eder.
class FakeActivityData implements ActivityReader, ActivityStore {
  final StreamController<List<ActivityRecord>> controller =
      StreamController<List<ActivityRecord>>.broadcast();
  final List<ActivityRecord> saved = [];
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

  @override
  Future<void> addActivity(ActivityRecord activity, {String? id}) async {
    saved.add(activity);
  }

  void pushAll() => controller.add(List.of(saved));
}

ActivityRecord _record(
  String id,
  ActivityType type, {
  DateTime? startedAt,
  double distanceMeters = 5000,
}) {
  final start = startedAt ?? DateTime(2026, 8, 13, 7, 0);
  return ActivityRecord(
    id: id,
    userId: 'u1',
    type: type,
    startedAt: start,
    duration: const Duration(minutes: 30),
    distanceMeters: distanceMeters,
    avgSpeedKmh: 10,
    calories: 360,
    createdAt: start,
  );
}

void main() {
  late FakeActivityData data;
  late ActivityCubit cubit;

  setUp(() {
    data = FakeActivityData();
    cubit = ActivityCubit(data);
  });

  tearDown(() async {
    await cubit.close();
    await data.controller.close();
  });

  test('başlangıç durumu ActivityLoading', () {
    expect(cubit.state, isA<ActivityLoading>());
  });

  test(
    'watch canlı akıştan gelen kayıtları ActivityLoaded olarak yayınlar',
    () async {
      cubit.watch();
      data.controller.add([
        _record('a1', ActivityType.run),
        _record('a2', ActivityType.walk),
      ]);
      await pumpEventQueue();

      final state = cubit.state;
      expect(state, isA<ActivityLoaded>());
      final loaded = state as ActivityLoaded;
      expect(loaded.activities, hasLength(2));
      expect(loaded.visible, hasLength(2));
      expect(loaded.filter, ActivityTypeFilter.all);
    },
  );

  test(
    'setFilter görünür listeyi türe göre daraltır (veri yeniden çekilmez)',
    () async {
      cubit.watch();
      data.controller.add([
        _record('a1', ActivityType.run),
        _record('a2', ActivityType.walk),
        _record('a3', ActivityType.bike),
        _record('a4', ActivityType.run),
      ]);
      await pumpEventQueue();

      cubit.setFilter(ActivityTypeFilter.run);
      var loaded = cubit.state as ActivityLoaded;
      expect(loaded.filter, ActivityTypeFilter.run);
      expect(loaded.activities, hasLength(4));
      expect(loaded.visible, hasLength(2));
      expect(loaded.visible.every((a) => a.type == ActivityType.run), isTrue);

      cubit.setFilter(ActivityTypeFilter.bike);
      loaded = cubit.state as ActivityLoaded;
      expect(loaded.visible.single.type, ActivityType.bike);
    },
  );

  test('filtre sonucu boşsa isEmpty true olur', () async {
    cubit.watch();
    data.controller.add([_record('a1', ActivityType.walk)]);
    await pumpEventQueue();

    cubit.setFilter(ActivityTypeFilter.bike);
    final loaded = cubit.state as ActivityLoaded;
    expect(loaded.isEmpty, isTrue);
  });

  test('stream hata verirse ActivityError yayınlanır', () async {
    cubit.watch();
    data.controller.addError(Exception('boom'));
    await pumpEventQueue();

    expect(cubit.state, isA<ActivityError>());
    expect((cubit.state as ActivityError).message, isNotEmpty);
  });

  test(
    'refresh çekilen listeyi yayınlar ve hata durumunda ActivityError üretir',
    () async {
      data.fetchResult = [_record('r1', ActivityType.run)];
      await cubit.refresh();
      var loaded = cubit.state as ActivityLoaded;
      expect(loaded.activities.single.id, 'r1');

      data.failFetch = true;
      await cubit.refresh();
      expect(cubit.state, isA<ActivityError>());
    },
  );

  test(
    'reset aboneliği iptal eder, sıfırlar ve yeniden watch çalışır',
    () async {
      cubit.watch();
      data.controller.add([_record('a1', ActivityType.run)]);
      await pumpEventQueue();
      expect(cubit.state, isA<ActivityLoaded>());

      cubit.reset();
      expect(cubit.state, isA<ActivityLoading>());

      cubit.watch();
      data.controller.add([_record('b1', ActivityType.bike)]);
      await pumpEventQueue();
      final loaded = cubit.state as ActivityLoaded;
      expect(loaded.activities.single.id, 'b1');
    },
  );

  test(
    'ActivityStore ile kayıt yazıldığında ActivityReader akışı yenilenirse '
    'liste otomatik güncellenir (kayıt → liste entegrasyon sınırı)',
    () async {
      cubit.watch();
      data.controller.add(const []);
      await pumpEventQueue();
      expect((cubit.state as ActivityLoaded).isEmpty, isTrue);

      final newRecord = _record(
        'new1',
        ActivityType.walk,
        startedAt: DateTime(2026, 8, 13, 9, 0),
      );
      await data.addActivity(newRecord); // ActivityStore yazma sınırı
      data.pushAll(); // Firestore snapshot'unu taklit et
      await pumpEventQueue();

      final loaded = cubit.state as ActivityLoaded;
      expect(loaded.activities.single.id, 'new1');
      expect(data.saved, hasLength(1));
    },
  );
}
