import 'package:equatable/equatable.dart';

import '../data/models/activity_record.dart';
import '../data/models/activity_type.dart';

/// Aktiviteler listesinde uygulanan tür filtresi (tümü / koşu / yürüyüş / bisiklet).
enum ActivityTypeFilter { all, run, walk, bike }

/// [ActivityTypeFilter] için etiket / tür eşleme yardımcıları.
extension ActivityTypeFilterX on ActivityTypeFilter {
  /// Kullanıcıya gösterilebilir Türkçe etiket.
  String get label => switch (this) {
    ActivityTypeFilter.all => 'Tümü',
    ActivityTypeFilter.run => 'Koşu',
    ActivityTypeFilter.walk => 'Yürüyüş',
    ActivityTypeFilter.bike => 'Bisiklet',
  };

  /// Filtrenin karşılık geldiği aktivite türü; `all` için null (filtre yok).
  ActivityType? get type => switch (this) {
    ActivityTypeFilter.all => null,
    ActivityTypeFilter.run => ActivityType.run,
    ActivityTypeFilter.walk => ActivityType.walk,
    ActivityTypeFilter.bike => ActivityType.bike,
  };

  /// [ActivityType]'ten filtresine çevirir.
  static ActivityTypeFilter fromType(ActivityType? type) => switch (type) {
    null => ActivityTypeFilter.all,
    ActivityType.run => ActivityTypeFilter.run,
    ActivityType.walk => ActivityTypeFilter.walk,
    ActivityType.bike => ActivityTypeFilter.bike,
  };
}

/// Aktivite listesi durumu.
///
/// Firebase'den canlı akış ([ActivityCubit.watch]) ya da tek seferlik çekme
/// ([ActivityCubit.refresh]) ile doldurulur. Her durumda loading / empty /
/// error durumları UI'da net biçimde ayrışır.
sealed class ActivityState extends Equatable {
  const ActivityState();

  @override
  List<Object?> get props => const [];
}

/// İlk yükleme sürüyor (abonelik kurulmadan önceki / çekme başlamadan önceki hâl).
class ActivityLoading extends ActivityState {
  const ActivityLoading();
}

/// Aktivite listesi yüklendi. [filter] ile görünür küme ([visible]) daralır.
class ActivityLoaded extends ActivityState {
  const ActivityLoaded({required this.activities, required this.filter});

  /// Tüm aktiviteler (en yeniden eskiye; repository sıralaması).
  final List<ActivityRecord> activities;

  /// Aktif tür filtresi.
  final ActivityTypeFilter filter;

  /// [filter]'a göre daraltılmış görünür aktivite listesi.
  List<ActivityRecord> get visible {
    final type = filter.type;
    if (type == null) return activities;
    return activities.where((a) => a.type == type).toList();
  }

  /// Görünür küme boş mu? (filtre sonucu ya da hiç aktivite yok.)
  bool get isEmpty => visible.isEmpty;

  @override
  List<Object?> get props => [activities, filter];
}

/// Liste yüklenemedi (ağ / Firestore hatası).
class ActivityError extends ActivityState {
  const ActivityError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
