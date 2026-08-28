import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:ritma/activity/bloc/recording_cubit.dart';
import 'package:ritma/activity/bloc/recording_state.dart';
import 'package:ritma/activity/data/activity_store.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/activity/data/models/track_point.dart';
import 'package:ritma/activity/service/location_tracking_service.dart';

/// Kontrollü [LocationTrackingService] fake'i: izin/servis sonuçları ve
/// nokta akışı test tarafından yönlendirilir.
class _FakeLocationService implements LocationTrackingService {
  bool permissionGranted = true;
  bool requestResult = true;
  bool serviceEnabled = true;

  int requestCount = 0;
  int streamCount = 0;
  LocationAccuracy? lastAccuracy;
  int? lastMinimumDistance;

  final StreamController<TrackPoint> controller =
      StreamController<TrackPoint>.broadcast();

  @override
  Future<bool> isPermissionGranted() async => permissionGranted;

  @override
  Future<bool> requestPermission() async {
    requestCount++;
    return requestResult;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Stream<TrackPoint> positionStream({
    LocationAccuracy accuracy = LocationAccuracy.high,
    int minimumDistanceMeters = 5,
  }) {
    streamCount++;
    lastAccuracy = accuracy;
    lastMinimumDistance = minimumDistanceMeters;
    return controller.stream;
  }

  Future<void> dispose() => controller.close();
}

/// Kaydedilen kayıtları toplayan fake [ActivityStore].
class _FakeActivityStore implements ActivityStore {
  final List<ActivityRecord> saved = [];
  Object? error;
  int saveCount = 0;

  @override
  Future<void> addActivity(ActivityRecord activity, {String? id}) async {
    saveCount++;
    if (error != null) throw error!;
    saved.add(activity);
  }
}

TrackPoint _point(double lat, double lng, {DateTime? ts, double? accuracy}) {
  return TrackPoint(
    latitude: lat,
    longitude: lng,
    timestamp: ts ?? DateTime(2026, 8, 13, 7, 0),
    accuracyMeters: accuracy,
  );
}

void main() {
  late _FakeLocationService location;
  late _FakeActivityStore store;

  setUp(() {
    location = _FakeLocationService();
    store = _FakeActivityStore();
  });

  tearDown(() async {
    await location.dispose();
  });

  /// fakeAsync içinde saat kaynağı [async.elapsed]'e bağlı bir cubit kurar.
  RecordingCubit buildCubit(
    FakeAsync async, {
    String? Function()? currentUserId,
  }) {
    final base = DateTime(2026, 8, 13, 7, 0);
    return RecordingCubit(
      locationService: location,
      activityStore: store,
      currentUserId: currentUserId ?? () => 'u1',
      now: () => base.add(async.elapsed),
    );
  }

  group('RecordingCubit — başlangıç ve tür seçimi', () {
    test('başlangıç durumu idle ve varsayılan tür run', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        expect(cubit.state, const RecordingIdle());
        expect(cubit.state.isIdle, isTrue);
        expect((cubit.state as RecordingIdle).selectedType, ActivityType.run);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('selectType idle durumunda seçilen türü günceller', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        cubit.selectType(ActivityType.bike);
        expect((cubit.state as RecordingIdle).selectedType, ActivityType.bike);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });
  });

  group('RecordingCubit — start', () {
    test('izin zaten verilmişse doğrudan recording durumuna geçer', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        expect(cubit.state, isA<RecordingRequestingPermission>());
        async.flushMicrotasks();

        expect(cubit.state, isA<RecordingActive>());
        final active = cubit.state as RecordingActive;
        expect(active.type, ActivityType.run);
        expect(active.elapsed, Duration.zero);
        expect(active.points, isEmpty);
        expect(active.distanceMeters, 0);
        expect(location.streamCount, 1);
        expect(location.requestCount, 0);
        // Foreground akış varsayılan accuracy + min mesafe filtresiyle açılır.
        expect(location.lastAccuracy, LocationAccuracy.high);
        expect(location.lastMinimumDistance, 5);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('start verilen tür parametresiyle kayda başlar', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start(type: ActivityType.walk));
        async.flushMicrotasks();
        expect((cubit.state as RecordingActive).type, ActivityType.walk);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('izin yoksa ister; reddedilirse error durumuna geçer', () {
      fakeAsync((async) {
        location.permissionGranted = false;
        location.requestResult = false;
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();

        expect(cubit.state, isA<RecordingError>());
        expect(
          (cubit.state as RecordingError).message,
          'Konum izni verilmedi.',
        );
        expect(location.requestCount, 1);
        expect(location.streamCount, 0);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('izin verilirse akış açılır ve recording başlar', () {
      fakeAsync((async) {
        location.permissionGranted = false;
        location.requestResult = true;
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();

        expect(cubit.state, isA<RecordingActive>());
        expect(location.requestCount, 1);
        expect(location.streamCount, 1);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('konum servisi kapalıysa error durumuna geçer', () {
      fakeAsync((async) {
        location.serviceEnabled = false;
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();

        expect(cubit.state, isA<RecordingError>());
        expect(
          (cubit.state as RecordingError).message,
          'Konum servisi kapalı.',
        );
        expect(location.streamCount, 0);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('recording sürerken tekrar start çağrısı yeni akış açmaz', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        unawaited(cubit.start());
        async.flushMicrotasks();
        expect(location.streamCount, 1);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });
  });

  group('RecordingCubit — canlı metrikler', () {
    test('noktalar mesafeye eklenir ve canlı hız/tempo/max hız hesaplanır', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        final base = DateTime(2026, 8, 13, 7, 0);

        // İlk nokta: mesafe katkısı yok.
        location.controller.add(_point(41.0, 29.0, ts: base));
        async.flushMicrotasks();
        expect((cubit.state as RecordingActive).points, hasLength(1));
        expect((cubit.state as RecordingActive).distanceMeters, 0);

        // İkinci nokta: ~111.2m kuzey, 30 sn sonra → 13.34 km/h.
        location.controller.add(
          _point(41.001, 29.0, ts: base.add(const Duration(seconds: 30))),
        );
        async.flushMicrotasks();

        final active = cubit.state as RecordingActive;
        expect(active.points, hasLength(2));
        expect(active.distanceMeters, closeTo(111.2, 1));
        expect(active.currentSpeedKmh!, closeTo(13.34, 0.2));
        expect(active.currentPaceSecondsPerKm!, closeTo(269.9, 3));
        expect(active.maxSpeedKmh, closeTo(13.34, 0.2));

        // Üçüncü nokta: 0.001° boylam (~84m) 10 sn'de → daha hızlı.
        location.controller.add(
          _point(41.001, 29.001, ts: base.add(const Duration(seconds: 40))),
        );
        async.flushMicrotasks();
        final faster = cubit.state as RecordingActive;
        expect(faster.maxSpeedKmh, closeTo(30.2, 1));
        expect(faster.currentSpeedKmh!, closeTo(30.2, 1));
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('ticker süreyi canlı ilerletir', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        expect((cubit.state as RecordingActive).elapsed, Duration.zero);

        async.elapse(const Duration(seconds: 3));
        expect(
          (cubit.state as RecordingActive).elapsed,
          const Duration(seconds: 3),
        );
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('doğruluğu düşük GPS noktaları atlanır', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        final base = DateTime(2026, 8, 13, 7, 0);

        location.controller.add(_point(41.0, 29.0, ts: base, accuracy: 150));
        async.flushMicrotasks();
        expect((cubit.state as RecordingActive).points, isEmpty);

        // İyi doğruluklu nokta kabul edilir.
        location.controller.add(
          _point(
            41.001,
            29.0,
            ts: base.add(const Duration(seconds: 10)),
            accuracy: 8,
          ),
        );
        async.flushMicrotasks();
        expect((cubit.state as RecordingActive).points, hasLength(1));
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('jitter koruması: son noktaya çok yakın nokta atlanır', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        final base = DateTime(2026, 8, 13, 7, 0);

        location.controller.add(_point(41.0, 29.0, ts: base));
        async.flushMicrotasks();
        // 0.5m < minPointSpacing (1m) → atlanır.
        location.controller.add(
          _point(41.000004, 29.0, ts: base.add(const Duration(seconds: 1))),
        );
        async.flushMicrotasks();
        expect((cubit.state as RecordingActive).points, hasLength(1));
        expect((cubit.state as RecordingActive).distanceMeters, 0);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('konum akışı hatası verirse error durumuna geçer ve akış kapanır', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();

        location.controller.addError(Exception('gps'));
        async.flushMicrotasks();

        expect(cubit.state, isA<RecordingError>());
        expect((cubit.state as RecordingError).message, 'Konum akışı kesildi.');
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });
  });

  group('RecordingCubit — pause / resume', () {
    test('pause süreyi dondurur ve nokta toplamayı durdurur', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 10));
        final base = DateTime(2026, 8, 13, 7, 0);
        location.controller.add(_point(41.0, 29.0, ts: base));
        async.flushMicrotasks();

        cubit.pause();
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingPaused>());
        expect(
          (cubit.state as RecordingPaused).elapsed,
          const Duration(seconds: 10),
        );

        // Paused iken gelen noktalar toplanmaz (mevcut nokta korunur).
        location.controller.add(
          _point(41.001, 29.0, ts: base.add(const Duration(seconds: 5))),
        );
        async.flushMicrotasks();
        expect((cubit.state as RecordingPaused).points, hasLength(1));

        // Paused iken süre ilerlemez.
        async.elapse(const Duration(seconds: 10));
        expect(
          (cubit.state as RecordingPaused).elapsed,
          const Duration(seconds: 10),
        );
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('resume kaldığı yerden devam eder (pause süreye eklenmez)', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 5));

        cubit.pause();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 30)); // pause boyunca

        cubit.resume();
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingActive>());
        expect(
          (cubit.state as RecordingActive).elapsed,
          const Duration(seconds: 5),
        );

        async.elapse(const Duration(seconds: 10));
        expect(
          (cubit.state as RecordingActive).elapsed,
          const Duration(seconds: 15),
        );
        expect(location.streamCount, 2); // pause ve resume'da ayrı abonelik
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('recording değilken pause çağrısı yoksayılır', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        cubit.pause();
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingIdle>());
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });
  });

  group('RecordingCubit — stop / discard / save', () {
    test('stop özeti domain hesaplayıcılarıyla üretir', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        final base = DateTime(2026, 8, 13, 7, 0);
        location.controller.add(_point(41.0, 29.0, ts: base));
        location.controller.add(
          _point(41.001, 29.0, ts: base.add(const Duration(seconds: 30))),
        );
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 60));

        cubit.stop();
        async.flushMicrotasks();

        expect(cubit.state, isA<RecordingStopped>());
        final stopped = cubit.state as RecordingStopped;
        expect(stopped.duration, const Duration(seconds: 60));
        expect(stopped.distanceMeters, closeTo(111.2, 1));
        // 0.1112 km / (60/3600) sa = 6.67 km/sa
        expect(stopped.avgSpeedKmh, closeTo(6.67, 0.1));
        // 60 sn / 0.1112 km = 539.6 sn/km
        expect(stopped.avgPaceSecondsPerKm, closeTo(539.6, 3));
        // run MET 9.8 → 9.8*3.5*70/200*1dk = 12.005 kcal
        expect(stopped.calories, closeTo(12.0, 0.1));
        expect(stopped.maxSpeedKmh, closeTo(13.34, 0.2));
        expect(stopped.points, hasLength(2));
        expect(cubit.state.isStopped, isTrue);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('stop sonrası save kaydı ActivityStore üzerinden yazar', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 60));
        cubit.stop();
        async.flushMicrotasks();

        unawaited(cubit.save(note: 'Tempom iyiydi'));
        // save senkron bölümünde önce saving durumu basılır.
        expect(cubit.state, isA<RecordingSaving>());
        async.flushMicrotasks();

        expect(cubit.state, isA<RecordingSaved>());
        final saved = cubit.state as RecordingSaved;
        expect(saved.record.note, 'Tempom iyiydi');
        expect(saved.record.userId, 'u1');
        expect(saved.record.id, isNotEmpty);
        expect(store.saved, hasLength(1));
        expect(store.saved.single.id, saved.record.id);
        expect(saved.record.startedAt, DateTime(2026, 8, 13, 7, 0));
        expect(saved.record.duration, const Duration(seconds: 60));
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('stop edilmeden save çağrısı yoksayılır', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        unawaited(cubit.save());
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingActive>());
        expect(store.saveCount, 0);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('kullanıcı yokken save error durumuna geçer', () {
      fakeAsync((async) {
        final cubit = buildCubit(async, currentUserId: () => null);
        unawaited(cubit.start());
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 5));
        cubit.stop();
        async.flushMicrotasks();

        unawaited(cubit.save());
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingError>());
        expect(
          (cubit.state as RecordingError).message,
          'Kayıt için giriş yapmanız gerekiyor.',
        );
        expect(store.saveCount, 0);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('store hata fırlatırsa error durumuna geçer', () {
      fakeAsync((async) {
        store.error = Exception('firestore down');
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 5));
        cubit.stop();
        async.flushMicrotasks();

        unawaited(cubit.save());
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingError>());
        expect(
          (cubit.state as RecordingError).message,
          'Aktivite kaydedilemedi.',
        );
        expect(store.saveCount, 1);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('discard kaydetmeden idle durumuna döner', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 5));
        cubit.stop();
        async.flushMicrotasks();

        cubit.discard();
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingIdle>());
        expect((cubit.state as RecordingIdle).selectedType, ActivityType.run);
        expect(store.saveCount, 0);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('paused iken stop aktif süreyle özet üretir', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 10));
        cubit.pause();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 50)); // pause süresi

        cubit.stop();
        async.flushMicrotasks();
        final stopped = cubit.state as RecordingStopped;
        expect(stopped.duration, const Duration(seconds: 10));
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('selectType idle dışında yoksayılır', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        cubit.selectType(ActivityType.walk);
        expect((cubit.state as RecordingActive).type, ActivityType.run);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('reset hata durumundan idle döner', () {
      fakeAsync((async) {
        location.serviceEnabled = false;
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingError>());

        cubit.reset();
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingIdle>());
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('reset kaydedilen durumdan idle döner', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 5));
        cubit.stop();
        async.flushMicrotasks();
        unawaited(cubit.save());
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingSaved>());

        cubit.reset();
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingIdle>());
        expect((cubit.state as RecordingIdle).selectedType, ActivityType.run);
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });

    test('reset canlı kayıt sürerken yoksayılır (veri kaybı olmaz)', () {
      fakeAsync((async) {
        final cubit = buildCubit(async);
        unawaited(cubit.start());
        async.flushMicrotasks();

        cubit.reset();
        async.flushMicrotasks();
        expect(cubit.state, isA<RecordingActive>());
        unawaited(cubit.close());
        async.flushMicrotasks();
      });
    });
  });
}
