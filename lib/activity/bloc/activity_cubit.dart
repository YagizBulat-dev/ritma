import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/activity_reader.dart';
import '../data/models/activity_record.dart';
import 'activity_state.dart';

/// Kullanıcının aktivite listesini yönetir (canlı akış + tür filtresi).
///
/// # Akış
/// - [watch] Firestore snapshot akışına abone olur; her güncelleme (yeni kayıt,
///   güncelleme, silme) [ActivityLoaded] olarak yayınlanır. Kayıt ekranı
///   tamamlandığında liste ve ana sayfa özetleri **otomatik** güncellenir.
/// - [refresh] abonelikten bağımsız tek seferlik çekme yapar (pull-to-refresh
///   ve hata sonrası "Tekrar dene" için).
/// - [setFilter] yalnızca UI'da görünür küme kullanılan [ActivityTypeFilter]'i
///   günceller; veri yeniden çekilmez.
/// - [reset] oturum kapandığında aboneliği iptal eder ve durumu sıfırlar.
class ActivityCubit extends Cubit<ActivityState> {
  ActivityCubit(this._reader) : super(const ActivityLoading());

  final ActivityReader _reader;

  StreamSubscription<List<ActivityRecord>>? _subscription;
  ActivityTypeFilter _filter = ActivityTypeFilter.all;
  List<ActivityRecord> _latest = const [];

  /// Abonelik varsa yok sayar; yoksa canlı akışa bağlanır.
  void watch() {
    if (_subscription != null) return;
    _subscription = _reader.watchActivities().listen(
      (records) {
        _latest = records;
        emit(ActivityLoaded(activities: _latest, filter: _filter));
      },
      onError: (Object _) {
        emit(const ActivityError('Aktiviteler yüklenemedi.'));
      },
    );
  }

  /// Veriyi bir kez çeker (canlı abonelikten bağımsız). Hata durumunda
  /// [ActivityError] yayınlar.
  Future<void> refresh() async {
    try {
      final records = await _reader.fetchActivities();
      _latest = records;
      emit(ActivityLoaded(activities: _latest, filter: _filter));
    } catch (_) {
      emit(const ActivityError('Aktiviteler yüklenemedi.'));
    }
  }

  /// Görünür tür filtresini günceller. Yalnızca yüklü durumdayken etkilidir.
  void setFilter(ActivityTypeFilter filter) {
    if (state is! ActivityLoaded) return;
    if (filter == _filter) return;
    _filter = filter;
    emit(ActivityLoaded(activities: _latest, filter: _filter));
  }

  /// Canlı aboneliği kapatır ve durumu sıfırlar (oturum kapanınca çağrılır).
  void reset() {
    _subscription?.cancel();
    _subscription = null;
    _latest = const [];
    _filter = ActivityTypeFilter.all;
    if (!isClosed) emit(const ActivityLoading());
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await super.close();
  }
}
