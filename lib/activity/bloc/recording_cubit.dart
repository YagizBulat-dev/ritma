import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../metrics/calculators/calorie_calculator.dart';
import '../../metrics/calculators/pace_calculator.dart';
import '../../metrics/calculators/speed_calculator.dart';
import '../data/activity_store.dart';
import '../data/models/activity_record.dart';
import '../data/models/activity_type.dart';
import '../data/models/track_point.dart';
import '../domain/track_math.dart';
import '../service/location_tracking_service.dart';
import 'recording_state.dart';

/// Canlı GPS kaydı oturumunu yönetir.
///
/// # Bağımlılıklar (dependency injection)
/// - [LocationTrackingService]: izin / servis kontrolü ve ön plan konum akışı
///   (geolocator wrapper). Cubit hiçbir doğrudan platform çağrısı yapmaz.
/// - [ActivityStore]: kaydedilen kaydı Firestore'a yazar (üretimde
///   `ActivityRepository`).
/// - [currentUserId]: kaydın sahibini belirler (testlerde fake sağlanır).
/// - [now]: saat kaynağı (elapsed hesabı; testlerde fake clock verilir).
///
/// # Akış
/// `selectType` → `start` (izin + servis + akış) → recording ⇄ `pause`/`resume`
/// → `stop` (özet) → opsiyonel not ile `save` → saved, ya da `discard` → idle.
class RecordingCubit extends Cubit<RecordingState> {
  RecordingCubit({
    required this._locationService,
    required this._activityStore,
    String? Function()? currentUserId,
    DateTime Function()? now,
    ActivityType initialType = ActivityType.run,
    this._tickInterval = const Duration(seconds: 1),
    this._maxAccuracyMeters = 100,
    this._minPointSpacingMeters = 1,
  }) : _currentUserId = currentUserId ?? (() => null),
       _now = now ?? DateTime.now,
       _type = initialType,
       super(RecordingIdle(selectedType: initialType));

  final LocationTrackingService _locationService;
  final ActivityStore _activityStore;
  final String? Function() _currentUserId;
  final DateTime Function() _now;
  final Duration _tickInterval;

  /// Doğruluk eşiği: üzerindeki GPS düzeltmeleri (metre) atlanır.
  final double _maxAccuracyMeters;

  /// İki nokta arası minimum mesafe (metre): GPS sıçrama/jitter koruması.
  final double _minPointSpacingMeters;

  StreamSubscription<TrackPoint>? _positionSub;
  Timer? _ticker;

  ActivityType _type;
  DateTime _startedAt = DateTime.now();
  Duration _elapsedBeforeSegment = Duration.zero;
  DateTime _segmentStartedAt = DateTime.now();
  double _distanceMeters = 0;
  double _maxSpeedKmh = 0;
  final List<TrackPoint> _points = [];

  /// Idle durumunda seçilen aktivite türünü günceller.
  void selectType(ActivityType type) {
    if (state is! RecordingIdle) return;
    _type = type;
    emit(RecordingIdle(selectedType: type));
  }

  /// İzin kontrolü + (gerekirse) istek, servis kontrolü ve konum akışını açar.
  Future<void> start({ActivityType? type}) async {
    if (state is RecordingActive || state is RecordingPaused) return;
    if (type != null) _type = type;
    emit(const RecordingRequestingPermission());
    try {
      final granted = await _ensurePermission();
      if (!granted) {
        emit(const RecordingError('Konum izni verilmedi.'));
        return;
      }
      if (!await _locationService.isLocationServiceEnabled()) {
        emit(const RecordingError('Konum servisi kapalı.'));
        return;
      }
      _beginRecording();
    } catch (_) {
      emit(const RecordingError('Kayıt başlatılamadı.'));
    }
  }

  /// Kaydı duraklatır: süre donar, konum akışı kapatılır.
  void pause() {
    final current = state;
    if (current is! RecordingActive) return;
    final elapsed = _activeElapsed();
    _elapsedBeforeSegment = elapsed;
    _teardown();
    emit(
      RecordingPaused(
        type: current.type,
        startedAt: _startedAt,
        elapsed: elapsed,
        distanceMeters: current.distanceMeters,
        avgSpeedKmh: current.avgSpeedKmh,
        avgPaceSecondsPerKm: current.avgPaceSecondsPerKm,
        calories: current.calories,
        maxSpeedKmh: current.maxSpeedKmh,
        points: current.points,
      ),
    );
  }

  /// Duraklatılmış kaydı devam ettirir: akış yeniden açılır, süre kaldığı
  /// yerden işler.
  void resume() {
    if (state is! RecordingPaused) return;
    _segmentStartedAt = _now();
    _subscribe();
    _ticker = Timer.periodic(_tickInterval, (_) => _emitLive());
    _emitLive();
  }

  /// Kaydı bitirir ve özet ekranına ([RecordingStopped]) geçer.
  void stop() {
    if (state is! RecordingLive) return;
    final duration = _activeElapsed();
    final avgSpeed = averageSpeedKmh(
      distanceMeters: _distanceMeters,
      duration: duration,
    );
    final avgPace = runPaceSecondsPerKm(
      distanceMeters: _distanceMeters,
      duration: duration,
    );
    final calories = estimatedCaloriesForType(type: _type, duration: duration);
    _teardown();
    emit(
      RecordingStopped(
        type: _type,
        startedAt: _startedAt,
        duration: duration,
        distanceMeters: _distanceMeters,
        avgSpeedKmh: avgSpeed ?? 0,
        avgPaceSecondsPerKm: avgPace,
        calories: calories,
        maxSpeedKmh: _maxSpeedKmh,
        points: List.unmodifiable(_points),
      ),
    );
  }

  /// Kaydı kaydetmeden atar ve idle'a döner.
  void discard() {
    if (state is! RecordingLive && state is! RecordingStopped) return;
    _teardown();
    emit(RecordingIdle(selectedType: _type));
  }

  /// Akışı tür seçimi ekranına döndürür (hata sonrası / kayıt tamamlandıktan
  /// sonra). Canlı kayıt ya da yazma sürerken çağrılırsa veri kaybını önlemek
  /// için yoksayılır.
  void reset() {
    if (state is RecordingActive || state is RecordingPaused) return;
    if (state is RecordingSaving) return;
    _teardown();
    emit(RecordingIdle(selectedType: _type));
  }

  /// Stop sonrası özeti opsiyonel [note] ile kaydeder.
  ///
  /// Kayıt, kullanıcının gördüğü özetle birebir tutarlı olacak şekilde
  /// [RecordingStopped] değerlerinden üretilir (oturum süresi wall-clock
  /// aktif süredir; `ActivityRecord.computed`'un rota noktası süresiyle
  /// örtüşmeyebilir).
  Future<void> save({String? note}) async {
    final current = state;
    if (current is! RecordingStopped) return;
    final userId = _currentUserId();
    if (userId == null || userId.isEmpty) {
      emit(const RecordingError('Kayıt için giriş yapmanız gerekiyor.'));
      return;
    }
    final now = _now();
    final record = ActivityRecord(
      id: const Uuid().v4(),
      userId: userId,
      type: current.type,
      startedAt: current.startedAt,
      duration: current.duration,
      distanceMeters: current.distanceMeters,
      avgSpeedKmh: current.avgSpeedKmh,
      avgPaceSecondsPerKm: current.avgPaceSecondsPerKm,
      calories: current.calories,
      maxSpeedKmh: current.maxSpeedKmh > 0 ? current.maxSpeedKmh : null,
      points: current.points,
      note: note,
      createdAt: now,
      updatedAt: now,
    );
    emit(RecordingSaving(record: record));
    try {
      await _activityStore.addActivity(record, id: record.id);
      emit(RecordingSaved(record: record));
    } catch (_) {
      emit(const RecordingError('Aktivite kaydedilemedi.'));
    }
  }

  @override
  Future<void> close() async {
    _teardown();
    await super.close();
  }

  // --- İç yardımcılar ------------------------------------------------------

  Future<bool> _ensurePermission() async {
    if (await _locationService.isPermissionGranted()) return true;
    return _locationService.requestPermission();
  }

  void _beginRecording() {
    _points.clear();
    _distanceMeters = 0;
    _maxSpeedKmh = 0;
    _elapsedBeforeSegment = Duration.zero;
    _startedAt = _now();
    _segmentStartedAt = _startedAt;
    _subscribe();
    _ticker?.cancel();
    _ticker = Timer.periodic(_tickInterval, (_) => _emitLive());
    _emitLive();
  }

  void _subscribe() {
    _positionSub?.cancel();
    _positionSub = _locationService.positionStream().listen(
      _onPosition,
      onError: (Object _) => _onStreamEnded('Konum akışı kesildi.'),
      onDone: () => _onStreamEnded('Konum akışı sonlandı.'),
    );
  }

  void _onPosition(TrackPoint point) {
    if (state is! RecordingActive) return;
    // Doğruluk filtresi: düşük kaliteli GPS düzeltmelerini atla.
    final accuracy = point.accuracyMeters;
    if (accuracy != null && accuracy > _maxAccuracyMeters) return;
    if (_points.isNotEmpty) {
      final last = _points.last;
      // Jitter / sıçrama koruması: çok yakın veya zamanı ilerlememiş nokta atla.
      final delta = haversineDistanceMetersBetween(last, point);
      if (delta < _minPointSpacingMeters) return;
      if (!point.timestamp.isAfter(last.timestamp)) return;
      _distanceMeters += delta;
      final speed = _speedFromDelta(delta, last.timestamp, point.timestamp);
      if (speed != null && speed > _maxSpeedKmh) _maxSpeedKmh = speed;
    }
    _points.add(point);
    _emitLive();
  }

  void _emitLive() {
    final elapsed = _activeElapsed();
    final avgSpeed = averageSpeedKmh(
      distanceMeters: _distanceMeters,
      duration: elapsed,
    );
    final avgPace = runPaceSecondsPerKm(
      distanceMeters: _distanceMeters,
      duration: elapsed,
    );
    final calories = estimatedCaloriesForType(type: _type, duration: elapsed);
    final liveSpeed = _liveSpeedKmh();
    final livePace = liveSpeed != null && liveSpeed > 0
        ? 3600 / liveSpeed
        : null;
    emit(
      RecordingActive(
        type: _type,
        startedAt: _startedAt,
        elapsed: elapsed,
        distanceMeters: _distanceMeters,
        avgSpeedKmh: avgSpeed ?? 0,
        avgPaceSecondsPerKm: avgPace,
        calories: calories,
        maxSpeedKmh: _maxSpeedKmh,
        currentSpeedKmh: liveSpeed,
        currentPaceSecondsPerKm: livePace,
        points: List.unmodifiable(_points),
      ),
    );
  }

  void _onStreamEnded(String message) {
    if (state is! RecordingActive) return;
    _ticker?.cancel();
    _ticker = null;
    _positionSub?.cancel();
    _positionSub = null;
    emit(RecordingError(message));
  }

  /// Konum aboneliğini ve ticker'ı kapatır. Platform tarafındaki asıl
  /// durdurma (geolocator `cancel`) beklenmez; abonelik iptal edildikten sonra
  /// gelen noktalar `_onPosition` içindeki durum kontrolüyle yok sayılır.
  void _teardown() {
    _ticker?.cancel();
    _ticker = null;
    _positionSub?.cancel();
    _positionSub = null;
  }

  /// Aktif segment süresi dahil, oturumun toplam aktif süresi.
  Duration _activeElapsed() {
    final base = _elapsedBeforeSegment;
    if (state is RecordingActive) {
      final segment = _now().difference(_segmentStartedAt);
      return segment.isNegative ? base : base + segment;
    }
    return base;
  }

  /// Son iki noktadan türetilen anlık hız (km/sa).
  double? _liveSpeedKmh() {
    if (_points.length < 2) return null;
    final a = _points[_points.length - 2];
    final b = _points[_points.length - 1];
    return _speedFromDelta(
      haversineDistanceMetersBetween(a, b),
      a.timestamp,
      b.timestamp,
    );
  }

  double? _speedFromDelta(double deltaMeters, DateTime from, DateTime to) {
    final seconds = to.difference(from).inMilliseconds / 1000;
    if (seconds <= 0) return null;
    return (deltaMeters / seconds) * 3.6;
  }
}
