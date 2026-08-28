import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../bloc/recording_cubit.dart';
import '../../bloc/recording_state.dart';
import '../../data/activity_repository.dart';
import '../../data/models/activity_type.dart';
import '../../service/location_tracking_service.dart';
import '../activity_formatters.dart';
import '../widgets/activity_map_view.dart';
import '../widgets/activity_metrics_view.dart';

/// Açık hava aktivite kayıt ekranı.
///
/// GPS / iş mantığı içermez — tüm akış [RecordingCubit]'e devredilir; bu ekran
/// yalnızca durum makinesini görselleştirir:
///
/// - **idle**: aktivite türü seçimi (koşu / yürüyüş / bisiklet) + başlat
/// - **permission**: konum izni / servis kontrolü
/// - **recording / paused**: canlı harita (flutter_map + polyline), süre,
///   mesafe, tempo (koşu) ya da hız (yürüyüş/bisiklet), pause/resume, stop,
///   discard
/// - **stopped**: rota önizlemesi + toplam metrikler + opsiyonel not ve
///   Firebase'e kaydet / vazgeç
/// - **saving / saved / error**: yazma durumu ve hata görünümleri
class RecordingScreen extends StatefulWidget {
  const RecordingScreen({
    super.key,
    this.cubit,
    this.initialType = ActivityType.run,
  });

  /// Test / shell entegrasyonunda dışarıdan verilebilir. Verilmezse ekran
  /// üretim bağımlılıklarıyla (geolocator + Firestore) kendini kurar.
  final RecordingCubit? cubit;

  /// Tür seçimi ekranında başlangıçta seçili gösterilecek aktivite türü
  /// (ana sayfadaki "hızlı başlatma" akışı için).
  final ActivityType initialType;

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen> {
  late final RecordingCubit _cubit;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cubit =
        widget.cubit ??
        RecordingCubit(
          locationService: const GeolocatorLocationTrackingService(),
          activityStore: ActivityRepository(),
          currentUserId: () => FirebaseAuth.instance.currentUser?.uid,
          initialType: widget.initialType,
        );
  }

  @override
  void dispose() {
    _noteController.dispose();
    if (widget.cubit == null) _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: BlocConsumer<RecordingCubit, RecordingState>(
        listener: (context, state) {
          if (state is RecordingSaved) _noteController.clear();
        },
        builder: (context, state) {
          return Scaffold(
            appBar: AppBar(title: Text(_titleFor(state))),
            body: switch (state) {
              RecordingIdle() => _IdleView(
                selectedType: state.selectedType,
                onSelectType: _cubit.selectType,
                onStart: () => _cubit.start(type: state.selectedType),
              ),
              RecordingRequestingPermission() => const _PermissionView(),
              RecordingActive() => _LiveView(
                state: state,
                onPause: _cubit.pause,
                onResume: _cubit.resume,
                onStop: _cubit.stop,
                onDiscard: _confirmDiscard,
              ),
              RecordingPaused() => _LiveView(
                state: state,
                onPause: _cubit.pause,
                onResume: _cubit.resume,
                onStop: _cubit.stop,
                onDiscard: _confirmDiscard,
              ),
              RecordingStopped() => _SummaryView(
                state: state,
                noteController: _noteController,
                onSave: _save,
                onDiscard: _cubit.discard,
              ),
              RecordingSaving() => const _SavingView(),
              RecordingSaved() => _SavedView(onDone: _cubit.reset),
              RecordingError() => _ErrorView(
                message: state.message,
                onRetry: () => _cubit.start(),
                onDismiss: _cubit.reset,
              ),
            },
          );
        },
      ),
    );
  }

  Future<void> _save() async {
    await _cubit.save(note: _noteController.text);
  }

  Future<void> _confirmDiscard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kaydı iptal et?'),
        content: const Text('Bu kayıt kaydedilmeden silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('İptal Et'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) _cubit.discard();
  }

  String _titleFor(RecordingState state) => switch (state) {
    RecordingLive() => state.type.label,
    RecordingStopped() => 'Kayıt',
    RecordingSaving() || RecordingSaved() => 'Kayıt',
    _ => 'Açık Hava',
  };
}

// ---------------------------------------------------------------------------
// Idle — aktivite türü seçimi
// ---------------------------------------------------------------------------

class _IdleView extends StatelessWidget {
  const _IdleView({
    required this.selectedType,
    required this.onSelectType,
    required this.onStart,
  });

  final ActivityType selectedType;
  final ValueChanged<ActivityType> onSelectType;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        const SizedBox(height: 12),
        Text(
          'Bugün nasıl hareket ediyorsun?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Başlat butonuyla konum izni istenir ve rota kaydı açılır.',
          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            for (final type in ActivityType.values) ...[
              Expanded(
                child: _TypeCard(
                  type: type,
                  selected: type == selectedType,
                  onTap: () => onSelectType(type),
                ),
              ),
              if (type != ActivityType.values.last) const SizedBox(width: 10),
            ],
          ],
        ),
        const SizedBox(height: 32),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          onPressed: onStart,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Başla'),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 15,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Kayıt için konum izni gerekli; rota cihazdan alınır.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final ActivityType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? AppColors.teal : scheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.teal.withValues(alpha: 0.14)
              : scheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.teal : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
        child: Column(
          children: [
            Icon(_iconFor(type), size: 30, color: color),
            const SizedBox(height: 8),
            Text(
              type.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconFor(ActivityType type) => switch (type) {
    ActivityType.run => Icons.directions_run,
    ActivityType.walk => Icons.directions_walk,
    ActivityType.bike => Icons.directions_bike,
  };
}

// ---------------------------------------------------------------------------
// Permission / saving / saved / error
// ---------------------------------------------------------------------------

class _PermissionView extends StatelessWidget {
  const _PermissionView();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(
            'Konum izni kontrol ediliyor…',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _SavingView extends StatelessWidget {
  const _SavingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Aktivite kaydediliyor…'),
        ],
      ),
    );
  }
}

class _SavedView extends StatelessWidget {
  const _SavedView({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.teal.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, size: 40, color: AppColors.teal),
            ),
            const SizedBox(height: 16),
            const Text(
              'Aktivite kaydedildi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Kaydın geçmiş aktivitelerinde görünecek.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 28),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(220, 48)),
              onPressed: onDone,
              child: const Text('Tamam'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    required this.onDismiss,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 52, color: AppColors.melon),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Konum iznini ve cihaz ayarlarını kontrol edip tekrar deneyebilirsin.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Tekrar dene'),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: onDismiss, child: const Text('Vazgeç')),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Live — kayıt sürüyor / duraklatılmış
// ---------------------------------------------------------------------------

class _LiveView extends StatelessWidget {
  const _LiveView({
    required this.state,
    required this.onPause,
    required this.onResume,
    required this.onStop,
    required this.onDiscard,
  });

  final RecordingLive state;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;
  final VoidCallback onDiscard;

  bool get _isPaused => state.isPaused;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: _LiveMetricsCard(state: state),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ActivityMapView(
                points: state.points,
                fitMode: ActivityMapFitMode.followLast,
                showCurrentMarker: true,
                placeholderMessage: 'Konum bekleniyor…',
              ),
              if (_isPaused)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x22000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.pause_circle_outline,
                          size: 20,
                          color: AppColors.melon,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Duraklatıldı',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ControlButton(
                  icon: Icons.delete_outline,
                  label: 'At',
                  outlined: true,
                  onTap: onDiscard,
                ),
                _ControlButton(
                  icon: _isPaused ? Icons.play_arrow : Icons.pause,
                  label: _isPaused ? 'Devam' : 'Duraklat',
                  big: true,
                  color: AppColors.teal,
                  onTap: _isPaused ? onResume : onPause,
                ),
                _ControlButton(
                  icon: Icons.stop_rounded,
                  label: 'Bitir',
                  color: AppColors.melon,
                  onTap: onStop,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LiveMetricsCard extends StatelessWidget {
  const _LiveMetricsCard({required this.state});

  final RecordingLive state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isRun = state.type == ActivityType.run;
    final primaryValue = isRun
        ? formatPaceCompact(
            state.currentPaceSecondsPerKm ?? state.avgPaceSecondsPerKm,
          )
        : formatSpeedKmh(state.currentSpeedKmh ?? state.avgSpeedKmh);
    final primaryLabel = isRun ? 'TEMPO' : 'HIZ';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SÜRE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              formatActivityDuration(state.elapsed),
              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _miniMetric(
                  scheme,
                  'MESAFE',
                  formatDistanceMeters(state.distanceMeters),
                ),
                _miniMetric(scheme, primaryLabel, primaryValue),
                _miniMetric(scheme, 'KALORİ', formatCalories(state.calories)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniMetric(ColorScheme scheme, String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.teal,
    this.big = false,
    this.outlined = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final bool big;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = big ? 72.0 : 58.0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: outlined ? Colors.transparent : color,
                border: outlined
                    ? Border.all(color: scheme.outline, width: 1.4)
                    : null,
              ),
              child: Icon(
                icon,
                color: outlined ? scheme.onSurfaceVariant : Colors.white,
                size: big ? 34 : 26,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Stopped — kayıt tamamlandı, özet + not + kaydet/vazgeç
// ---------------------------------------------------------------------------

class _SummaryView extends StatelessWidget {
  const _SummaryView({
    required this.state,
    required this.noteController,
    required this.onSave,
    required this.onDiscard,
  });

  final RecordingStopped state;
  final TextEditingController noteController;
  final VoidCallback onSave;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(
          children: [
            Icon(Icons.check_circle_outline, size: 22, color: AppColors.teal),
            const SizedBox(width: 8),
            Text(
              'Kayıt tamamlandı',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 220,
          child: ActivityMapView(
            points: state.points,
            fitMode: ActivityMapFitMode.fitBounds,
            showStartEndMarkers: true,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.schedule, size: 18, color: scheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Text(
                  formatActivityDateTime(state.startedAt),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  state.type.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.teal,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ActivityMetricsView(
          type: state.type,
          duration: state.duration,
          distanceMeters: state.distanceMeters,
          avgSpeedKmh: state.avgSpeedKmh,
          avgPaceSecondsPerKm: state.avgPaceSecondsPerKm,
          calories: state.calories,
          maxSpeedKmh: state.maxSpeedKmh > 0 ? state.maxSpeedKmh : null,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: noteController,
          maxLines: 3,
          maxLength: 280,
          decoration: const InputDecoration(
            labelText: 'Not (opsiyonel)',
            hintText: 'Bugünkü aktiviten hakkında…',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                onPressed: onDiscard,
                child: const Text('Vazgeç'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                onPressed: onSave,
                child: const Text('Kaydet'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
