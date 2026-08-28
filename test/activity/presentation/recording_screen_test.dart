import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:ritma/activity/bloc/recording_cubit.dart';
import 'package:ritma/activity/bloc/recording_state.dart';
import 'package:ritma/activity/data/activity_store.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/activity/data/models/track_point.dart';
import 'package:ritma/activity/presentation/screens/recording_screen.dart';
import 'package:ritma/activity/service/location_tracking_service.dart';

class _FakeLocationService implements LocationTrackingService {
  bool permissionGranted = true;
  bool requestResult = true;
  bool serviceEnabled = true;

  final StreamController<TrackPoint> controller =
      StreamController<TrackPoint>.broadcast();

  @override
  Future<bool> isPermissionGranted() async => permissionGranted;

  @override
  Future<bool> requestPermission() async => requestResult;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Stream<TrackPoint> positionStream({
    LocationAccuracy accuracy = LocationAccuracy.high,
    int minimumDistanceMeters = 5,
  }) {
    return controller.stream;
  }
}

class _FakeActivityStore implements ActivityStore {
  final List<ActivityRecord> saved = [];
  int saveCount = 0;

  @override
  Future<void> addActivity(ActivityRecord activity, {String? id}) async {
    saveCount++;
    saved.add(activity);
  }
}

TrackPoint _point(double lat, double lng, {DateTime? ts, double? accuracy}) =>
    TrackPoint(
      latitude: lat,
      longitude: lng,
      timestamp: ts ?? DateTime(2026, 8, 13, 7, 0),
      accuracyMeters: accuracy,
    );

void main() {
  late _FakeLocationService location;
  late _FakeActivityStore store;
  late RecordingCubit cubit;

  setUp(() {
    location = _FakeLocationService();
    store = _FakeActivityStore();
    cubit = RecordingCubit(
      locationService: location,
      activityStore: store,
      currentUserId: () => 'u1',
    );
  });

  tearDown(() async {
    await location.controller.close();
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    // Özet görünümünün tüm içeriği (not alanı ve butonlar) görünür kalsın.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: RecordingScreen(cubit: cubit)));
  }

  /// Test gövdesinin sonunda çağrılır: ağacı söker ve cubit'in periyodik
  /// ticker'ını iptal eder (pending timer hatasını önler).
  Future<void> disposeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await cubit.close();
  }

  group('RecordingScreen — idle', () {
    testWidgets('tür seçimi kartları ve başlat butonu görünür', (tester) async {
      await pumpScreen(tester);

      expect(find.text('Koşu'), findsOneWidget);
      expect(find.text('Yürüyüş'), findsOneWidget);
      expect(find.text('Bisiklet'), findsOneWidget);
      expect(find.text('Başla'), findsOneWidget);
      expect(find.byType(RecordingScreen), findsOneWidget);

      await disposeApp(tester);
    });

    testWidgets(
      'tür kartına dokununca seçim güncellenir ve kayıt o türle başlar',
      (tester) async {
        await pumpScreen(tester);

        await tester.tap(find.text('Bisiklet'));
        await tester.pump();

        await tester.tap(find.text('Başla'));
        await tester.pump();

        expect(cubit.state, isA<RecordingActive>());
        expect((cubit.state as RecordingActive).type, ActivityType.bike);

        await disposeApp(tester);
      },
    );
  });

  group('RecordingScreen — hata durumları', () {
    testWidgets('izin reddedilirse hata görünümü gösterilir', (tester) async {
      location.permissionGranted = false;
      location.requestResult = false;
      await pumpScreen(tester);

      await tester.tap(find.text('Başla'));
      await tester.pump();

      expect(find.text('Konum izni verilmedi.'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsOneWidget);

      await disposeApp(tester);
    });

    testWidgets('konum servisi kapalıysa hata görünümü gösterilir', (
      tester,
    ) async {
      location.serviceEnabled = false;
      await pumpScreen(tester);

      await tester.tap(find.text('Başla'));
      await tester.pump();

      expect(find.text('Konum servisi kapalı.'), findsOneWidget);

      await disposeApp(tester);
    });

    testWidgets('hata görünümünden vazgeç tür seçimine döner', (tester) async {
      location.serviceEnabled = false;
      await pumpScreen(tester);

      await tester.tap(find.text('Başla'));
      await tester.pump();
      expect(find.text('Vazgeç'), findsOneWidget);

      await tester.tap(find.text('Vazgeç'));
      await tester.pump();

      expect(cubit.state.isIdle, isTrue);
      expect(find.text('Başla'), findsOneWidget);

      await disposeApp(tester);
    });
  });

  group('RecordingScreen — canlı kayıt', () {
    testWidgets('başlatınca canlı görünüm açılır: süre, kontroller', (
      tester,
    ) async {
      await pumpScreen(tester);

      await tester.tap(find.text('Başla'));
      await tester.pump();

      expect(cubit.state, isA<RecordingActive>());
      expect(find.text('SÜRE'), findsOneWidget);
      expect(find.text('00:00'), findsOneWidget);
      expect(find.text('Duraklat'), findsOneWidget);
      expect(find.text('Bitir'), findsOneWidget);
      expect(find.text('At'), findsOneWidget);

      await disposeApp(tester);
    });

    testWidgets('gelen GPS noktaları mesafeye yansır', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Başla'));
      await tester.pump();

      final base = DateTime(2026, 8, 13, 7, 0);
      location.controller.add(_point(41.0, 29.0, ts: base));
      await tester.pump();
      location.controller.add(
        _point(41.001, 29.0, ts: base.add(const Duration(seconds: 30))),
      );
      await tester.pump();

      final state = cubit.state as RecordingActive;
      expect(state.points, hasLength(2));
      expect(state.distanceMeters, closeTo(111.2, 1));
      expect(find.text('111 m'), findsOneWidget);

      await disposeApp(tester);
    });

    testWidgets('pause duraklatma görünümünü gösterir; resume devam ettirir', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Başla'));
      await tester.pump();

      await tester.tap(find.text('Duraklat'));
      await tester.pump();

      expect(cubit.state, isA<RecordingPaused>());
      expect(find.text('Duraklatıldı'), findsOneWidget);
      expect(find.text('Devam'), findsOneWidget);

      await tester.tap(find.text('Devam'));
      await tester.pump();

      expect(cubit.state, isA<RecordingActive>());
      expect(find.text('Duraklat'), findsOneWidget);

      await disposeApp(tester);
    });

    testWidgets('at (discard) onay sonrası tür seçimine döner', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Başla'));
      await tester.pump();

      await tester.tap(find.text('At'));
      await tester.pump();

      expect(find.text('Kaydı iptal et?'), findsOneWidget);
      await tester.tap(find.text('İptal Et'));
      await tester.pump();

      expect(cubit.state.isIdle, isTrue);
      expect(find.text('Başla'), findsOneWidget);

      await disposeApp(tester);
    });
  });

  group('RecordingScreen — stop ve kaydetme', () {
    testWidgets('stop sonrası özet görünümü: rota, metrikler, not', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Başla'));
      await tester.pump();

      final base = DateTime(2026, 8, 13, 7, 0);
      location.controller.add(_point(41.0, 29.0, ts: base));
      await tester.pump();
      location.controller.add(
        _point(41.001, 29.0, ts: base.add(const Duration(seconds: 30))),
      );
      await tester.pump();

      await tester.tap(find.text('Bitir'));
      await tester.pump();

      expect(cubit.state, isA<RecordingStopped>());
      expect(find.text('Kayıt tamamlandı'), findsOneWidget);
      expect(find.text('SÜRE'), findsOneWidget);
      expect(find.text('MESAFE'), findsOneWidget);
      expect(find.text('TEMPO'), findsOneWidget);
      expect(find.text('KALORİ'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Kaydet'), findsOneWidget);
      expect(find.text('Vazgeç'), findsOneWidget);

      await disposeApp(tester);
    });

    testWidgets('not girilip kaydedilirse store yazılır ve başarı açılır', (
      tester,
    ) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Başla'));
      await tester.pump();

      await tester.tap(find.text('Bitir'));
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'Sabah koşusu');
      await tester.tap(find.text('Kaydet'));
      await tester.pump();

      expect(cubit.state, isA<RecordingSaved>());
      expect(store.saveCount, 1);
      expect(store.saved.single.note, 'Sabah koşusu');
      expect(find.text('Aktivite kaydedildi'), findsOneWidget);

      await tester.tap(find.text('Tamam'));
      await tester.pump();

      expect(cubit.state.isIdle, isTrue);
      expect(find.text('Başla'), findsOneWidget);

      await disposeApp(tester);
    });

    testWidgets('özetten vazgeç kaydı atar ve idle döner', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Başla'));
      await tester.pump();
      await tester.tap(find.text('Bitir'));
      await tester.pump();

      await tester.tap(find.text('Vazgeç'));
      await tester.pump();

      expect(cubit.state.isIdle, isTrue);
      expect(store.saveCount, 0);
      expect(find.text('Başla'), findsOneWidget);

      await disposeApp(tester);
    });
  });
}
