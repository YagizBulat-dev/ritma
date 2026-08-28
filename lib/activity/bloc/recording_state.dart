import 'package:equatable/equatable.dart';

import '../data/models/activity_record.dart';
import '../data/models/activity_type.dart';
import '../data/models/track_point.dart';

/// Kayıt (recording) akışının durum makinesi.
///
/// # Geçişler
/// ```
/// idle ──start──▶ requestingPermission ──▶ recording ⇄ paused
///                                              │
/// recording/paused ──stop──▶ stopped ──save──▶ saving ──▶ saved
/// stopped ──discard──▶ idle        (hata: ▶ error, baştan başlanabilir)
/// ```
/// - **recording** ([RecordingActive]) ve **paused** ([RecordingPaused])
///   canlı metrikleri ortak [RecordingLive] üzerinde taşır.
/// - [RecordingStopped] kaydın özetini taşır; kullanıcı opsiyonel notu
///   girdikten sonra `save` çağrılır ve [RecordingSaved] ile bitilir.
sealed class RecordingState extends Equatable {
  const RecordingState();

  /// Idle ekranı (tür seçimi) görünüyor mu?
  bool get isIdle => this is RecordingIdle;

  /// Kayıt şu anda aktif (recording) mi?
  bool get isRecording => this is RecordingActive;

  /// Kayıt duraklatılmış (paused) mi?
  bool get isPaused => this is RecordingPaused;

  /// Canlı bir kayıt oturumu var mı (recording veya paused)?
  bool get isLive => this is RecordingLive;

  /// Özet ekranı (stop sonrası) görünüyor mu?
  bool get isStopped => this is RecordingStopped;
}

/// Tür seçim ekranı: henüz kayıt başlatılmamış.
class RecordingIdle extends RecordingState {
  const RecordingIdle({this.selectedType = ActivityType.run});

  /// Kayıt için seçilen aktivite türü (varsayılan koşu).
  final ActivityType selectedType;

  RecordingIdle withType(ActivityType type) =>
      RecordingIdle(selectedType: type);

  @override
  List<Object?> get props => [selectedType];
}

/// Konum izni kontrol / istek sürerken ara durum.
class RecordingRequestingPermission extends RecordingState {
  const RecordingRequestingPermission();

  @override
  List<Object?> get props => const [];
}

/// Recording ve paused ortak canlı metrik taşıyıcısı.
sealed class RecordingLive extends RecordingState {
  const RecordingLive({
    required this.type,
    required this.startedAt,
    required this.elapsed,
    required this.distanceMeters,
    required this.avgSpeedKmh,
    required this.avgPaceSecondsPerKm,
    required this.calories,
    required this.maxSpeedKmh,
    required this.points,
    this.currentSpeedKmh,
    this.currentPaceSecondsPerKm,
  });

  final ActivityType type;

  /// Oturumun başladığı an (ilk noktanın zamanı değil, start zamanı).
  final DateTime startedAt;

  /// Aktif geçen süre (pause süreleri hariç).
  final Duration elapsed;

  /// Toplam mesafe (haversine toplamı, metre).
  final double distanceMeters;

  /// Ortalama hız (km/sa) — `averageSpeedKmh` hesaplayıcısı.
  final double avgSpeedKmh;

  /// Ortalama koşu temposu (sn/km) — `runPaceSecondsPerKm` hesaplayıcısı.
  final double? avgPaceSecondsPerKm;

  /// Tahmini yakılan kalori — `estimatedCaloriesForType` hesaplayıcısı.
  final double calories;

  /// Anlık maksimum hız (km/sa).
  final double maxSpeedKmh;

  /// Şu ana kadar toplanan rota noktaları.
  final List<TrackPoint> points;

  /// Anlık hız (son iki noktadan türetilmiş, km/sa).
  final double? currentSpeedKmh;

  /// Anlık koşu temposu (sn/km).
  final double? currentPaceSecondsPerKm;

  @override
  List<Object?> get props => [
    type,
    startedAt,
    elapsed,
    distanceMeters,
    avgSpeedKmh,
    avgPaceSecondsPerKm,
    calories,
    maxSpeedKmh,
    currentSpeedKmh,
    currentPaceSecondsPerKm,
    points,
  ];
}

/// Kayıt sürüyor (canlı metriklerle).
class RecordingActive extends RecordingLive {
  const RecordingActive({
    required super.type,
    required super.startedAt,
    required super.elapsed,
    required super.distanceMeters,
    required super.avgSpeedKmh,
    required super.avgPaceSecondsPerKm,
    required super.calories,
    required super.maxSpeedKmh,
    required super.points,
    super.currentSpeedKmh,
    super.currentPaceSecondsPerKm,
  });
}

/// Kayıt duraklatılmış (elapsed donmuş, nokta toplanmıyor).
class RecordingPaused extends RecordingLive {
  const RecordingPaused({
    required super.type,
    required super.startedAt,
    required super.elapsed,
    required super.distanceMeters,
    required super.avgSpeedKmh,
    required super.avgPaceSecondsPerKm,
    required super.calories,
    required super.maxSpeedKmh,
    required super.points,
    super.currentSpeedKmh,
    super.currentPaceSecondsPerKm,
  });
}

/// Stop sonrası özet ekranı: kayıt tamamlandı, opsiyonel not ile kaydedilebilir
/// ya da `discard` ile atılabilir.
class RecordingStopped extends RecordingState {
  const RecordingStopped({
    required this.type,
    required this.startedAt,
    required this.duration,
    required this.distanceMeters,
    required this.avgSpeedKmh,
    required this.avgPaceSecondsPerKm,
    required this.calories,
    required this.maxSpeedKmh,
    required this.points,
  });

  final ActivityType type;
  final DateTime startedAt;

  /// Oturumun aktif geçen süresi (pause süreleri hariç).
  final Duration duration;

  final double distanceMeters;
  final double avgSpeedKmh;
  final double? avgPaceSecondsPerKm;
  final double calories;
  final double maxSpeedKmh;
  final List<TrackPoint> points;

  @override
  List<Object?> get props => [
    type,
    startedAt,
    duration,
    distanceMeters,
    avgSpeedKmh,
    avgPaceSecondsPerKm,
    calories,
    maxSpeedKmh,
    points,
  ];
}

/// Firestore'a yazma sürüyor (ara durum).
class RecordingSaving extends RecordingState {
  const RecordingSaving({required this.record});

  final ActivityRecord record;

  @override
  List<Object?> get props => [record];
}

/// Kayıt başarıyla kaydedildi.
class RecordingSaved extends RecordingState {
  const RecordingSaved({required this.record});

  final ActivityRecord record;

  @override
  List<Object?> get props => [record];
}

/// Akışta beklenmeyen bir durum oluştu (izin yok, servis kapalı, yazma hatası,
/// konum akışı koptu vb.).
class RecordingError extends RecordingState {
  const RecordingError(this.message);

  /// Kullanıcıya gösterilebilir hata mesajı.
  final String message;

  @override
  List<Object?> get props => [message];
}
