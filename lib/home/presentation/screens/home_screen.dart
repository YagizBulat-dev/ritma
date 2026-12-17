import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../activity/bloc/activity_cubit.dart';
import '../../../activity/bloc/activity_state.dart';
import '../../../activity/data/models/activity_record.dart';
import '../../../activity/data/models/activity_type.dart';
import '../../../activity/presentation/activity_formatters.dart';
import '../../../activity/presentation/activity_type_icons.dart';
import '../../../activity/presentation/screens/activity_detail_screen.dart';
import '../../../activity/presentation/screens/activity_list_screen.dart';
import '../../../activity/presentation/screens/recording_screen.dart';
import '../../../activity/presentation/widgets/activity_list_tile.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_views.dart';
import '../../../core/widgets/waveform_motif.dart';
import '../../../metrics/calculators/home_summary_calculator.dart';
import '../../../metrics/models/activity_summary.dart';
import '../../../metrics/models/home_summary.dart';
import '../../../metrics/models/rhythm_goal.dart';
import '../../../metrics/presentation/screens/metrics_screen.dart';

/// Ana Sayfa: bugünkü aktivite durumu, ritim skoru, haftalık/aylık özet,
/// toplam mesafe/süre, son aktiviteler ve hızlı başlatma eylemi.
///
/// Tüm veriler [ActivityCubit]'ten gelen canlı liste üzerinden saf
/// hesaplayıcılarla ([HomeSummaryCalculator]) üretilir; kayıt tamamlandığında
/// Firestore snapshot akışı otomatik olarak bu sayfayı günceller.
/// "Negatif streak / kaçırma" dili kullanılmaz.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Ritim skoru hesabında kullanılan varsayılan haftalık hedef.
  static const RhythmGoal defaultGoal = RhythmGoal(
    weeklyTargetSessions: 3,
    weeklyTargetMinutes: 150,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ana Sayfa'),
        actions: [
          IconButton(
            tooltip: 'Metrikler',
            icon: const Icon(Icons.show_chart),
            onPressed: () => _openMetrics(context),
          ),
          IconButton(
            tooltip: 'Tüm Aktiviteler',
            icon: const Icon(Icons.list_alt_outlined),
            onPressed: () => _openActivityList(context),
          ),
        ],
      ),
      body: BlocBuilder<ActivityCubit, ActivityState>(
        builder: (context, state) {
          if (state is ActivityLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is ActivityError) {
            return CenteredErrorView(
              message: state.message,
              onRetry: () => context.read<ActivityCubit>().refresh(),
            );
          }
          if (state is ActivityLoaded) {
            final summary = calculateHomeSummary(
              records: state.activities,
              referenceDate: DateTime.now(),
              goal: defaultGoal,
            );
            return RefreshIndicator(
              onRefresh: () => context.read<ActivityCubit>().refresh(),
              child: _HomeContent(
                summary: summary,
                onQuickStart: () => _openQuickStart(context),
                onOpenRecord: (record) => _openDetail(context, record),
              ),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Future<void> _openQuickStart(BuildContext context) async {
    final type = await showModalBottomSheet<ActivityType>(
      context: context,
      showDragHandle: true,
      builder: (context) => const _QuickStartSheet(),
    );
    if (type == null || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecordingScreen(initialType: type),
      ),
    );
  }

  void _openDetail(BuildContext context, ActivityRecord record) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityDetailScreen(record: record),
      ),
    );
  }

  void _openMetrics(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const MetricsScreen()),
    );
  }

  void _openActivityList(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ActivityListScreen()),
    );
  }
}

// ---------------------------------------------------------------------------
// Hızlı başlatma alt sayfası: tür seç
// ---------------------------------------------------------------------------

class _QuickStartSheet extends StatelessWidget {
  const _QuickStartSheet();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hızlı Başlat',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Hangi aktiviteyi kaydetmek istersin?',
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            for (final type in ActivityType.values) ...[
              _QuickStartOption(
                type: type,
                onTap: () => Navigator.of(context).pop(type),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickStartOption extends StatelessWidget {
  const _QuickStartOption({required this.type, required this.onTap});

  final ActivityType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.teal.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(activityTypeIcon(type), color: AppColors.teal, size: 22),
        ),
        title: Text(
          type.label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          _subtitleFor(type),
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        trailing: const Icon(Icons.chevron_right, color: AppColors.teal),
      ),
    );
  }

  static String _subtitleFor(ActivityType type) => switch (type) {
    ActivityType.run => 'Koşu temposu ve rota kaydı',
    ActivityType.walk => 'Yürüyüş temposu ve rota kaydı',
    ActivityType.bike => 'Bisiklet hızı ve rota kaydı',
  };
}

// ---------------------------------------------------------------------------
// Ana sayfa içerik
// ---------------------------------------------------------------------------

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    required this.summary,
    required this.onQuickStart,
    required this.onOpenRecord,
  });

  final HomeSummary summary;
  final VoidCallback onQuickStart;
  final ValueChanged<ActivityRecord> onOpenRecord;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        const WaveformMotif(),
        const SizedBox(height: 8),
        _RhythmCard(score: summary.rhythmScore),
        const SizedBox(height: 14),
        _QuickStartButton(onPressed: onQuickStart),
        const SizedBox(height: 20),
        _SectionTitle('Bugün'),
        const SizedBox(height: 8),
        _TodayCard(summary: summary.today),
        const SizedBox(height: 20),
        _SectionTitle('Özet'),
        const SizedBox(height: 8),
        _PeriodSummaryCard(title: 'Son 7 gün', summary: summary.week),
        const SizedBox(height: 10),
        _PeriodSummaryCard(title: 'Bu ay', summary: summary.month),
        const SizedBox(height: 20),
        _SectionTitle('Toplam'),
        const SizedBox(height: 8),
        _TotalCard(summary: summary.total),
        const SizedBox(height: 20),
        _SectionTitle('Son Aktiviteler'),
        const SizedBox(height: 8),
        if (summary.recent.isEmpty)
          const EmptyStateView(
            icon: Icons.route_outlined,
            title: 'Henüz aktivite yok',
            message:
                'İlk aktiviteni kaydettiğinde burada görünecek. Kısa bir '
                'yürüyüşle başlayabilirsin.',
          )
        else
          for (final record in summary.recent)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ActivityListTile(
                record: record,
                onTap: () => onOpenRecord(record),
              ),
            ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}

class _QuickStartButton extends StatefulWidget {
  const _QuickStartButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_QuickStartButton> createState() => _QuickStartButtonState();
}

class _QuickStartButtonState extends State<_QuickStartButton> {
  final _pulseKey = GlobalKey<_CheckInPulseState>();

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () {
          _pulseKey.currentState?.play();
          widget.onPressed();
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _CheckInPulse(key: _pulseKey),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hızlı Başlat',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tür seç ve koşu, yürüyüş ya da bisiklet kaydına başla.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.teal),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Ritim skoru
// ---------------------------------------------------------------------------

class _RhythmCard extends StatelessWidget {
  const _RhythmCard({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            SizedBox(
              width: 92,
              height: 92,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: score / 100,
                    strokeWidth: 9,
                    strokeCap: StrokeCap.round,
                    backgroundColor: scheme.surfaceContainerHighest,
                    color: AppColors.teal,
                  ),
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$score',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: scheme.onSurface,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          '/ 100',
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ritim Skoru',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _messageFor(score),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Son 7 ve 30 günün aktivite ritmine göre hesaplanır.',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Olumlu, teşvik edici mesajlar (ceza / eksiklik dili yok).
  static String _messageFor(int score) {
    if (score >= 70) return 'Harika bir ritim içindesin.';
    if (score >= 40) return 'Ritmin güçleniyor, devam et.';
    if (score > 0) return 'Her aktivite ritmini büyütür.';
    return 'İlk aktivitenle ritmini kur.';
  }
}

// ---------------------------------------------------------------------------
// Bugün kartı
// ---------------------------------------------------------------------------

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.summary});

  final ActivitySummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasActivity = summary.activityCount > 0;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: hasActivity
            ? Row(
                children: [
                  _stat(context, 'AKTİVİTE', '${summary.activityCount}'),
                  _divider(scheme),
                  _stat(
                    context,
                    'MESAFE',
                    formatDistanceMeters(summary.totalDistanceMeters),
                  ),
                  _divider(scheme),
                  _stat(
                    context,
                    'SÜRE',
                    formatActivityDuration(summary.totalDuration),
                  ),
                ],
              )
            : Row(
                children: [
                  Icon(
                    Icons.wb_sunny_outlined,
                    color: AppColors.teal,
                    size: 28,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bugün henüz aktivite yok',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Kısa bir yürüyüşle güne ritim katabilirsin.',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value) {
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
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(ColorScheme scheme) {
    return Container(
      width: 1,
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: scheme.outlineVariant.withValues(alpha: 0.6),
    );
  }
}

// ---------------------------------------------------------------------------
// Dönem özet kartı (hafta / ay)
// ---------------------------------------------------------------------------

class _PeriodSummaryCard extends StatelessWidget {
  const _PeriodSummaryCard({required this.title, required this.summary});

  final String title;
  final ActivitySummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _periodStat(
                  context,
                  'MESAFE',
                  formatDistanceMeters(summary.totalDistanceMeters),
                ),
                _periodStat(
                  context,
                  'SÜRE',
                  formatActivityDuration(summary.totalDuration),
                ),
                _periodStat(context, 'AKTİVİTE', '${summary.activityCount}'),
                _periodStat(context, 'AKTİF GÜN', '${summary.activeDayCount}'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _periodStat(BuildContext context, String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Toplam kart
// ---------------------------------------------------------------------------

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.summary});

  final ActivitySummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _totalStat(
                    context,
                    Icons.route_outlined,
                    formatDistanceMeters(summary.totalDistanceMeters),
                    'Toplam Mesafe',
                  ),
                ),
                Expanded(
                  child: _totalStat(
                    context,
                    Icons.schedule,
                    formatActivityDuration(summary.totalDuration),
                    'Toplam Süre',
                  ),
                ),
                Expanded(
                  child: _totalStat(
                    context,
                    Icons.check_circle_outline,
                    '${summary.activityCount}',
                    'Aktivite',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Toplam ${formatCalories(summary.totalCalories)} yakıldı',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _totalStat(
    BuildContext context,
    IconData icon,
    String value,
    String label,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Icon(icon, size: 20, color: AppColors.teal),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _CheckInPulse extends StatefulWidget {
  const _CheckInPulse({super.key});

  @override
  State<_CheckInPulse> createState() => _CheckInPulseState();
}

class _CheckInPulseState extends State<_CheckInPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void play() {
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) => SizedBox(
        width: 54,
        height: 54,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: 0.72 + (_animation.value * 0.38),
              child: Opacity(
                opacity: 0.18 * (1 - _animation.value),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.teal,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.expand(),
                ),
              ),
            ),
            child!,
          ],
        ),
      ),
      child: Container(
        width: 48,
        height: 48,
        decoration: const BoxDecoration(
          color: AppColors.teal,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.play_arrow_rounded,
          color: Colors.white,
          size: 30,
        ),
      ),
    );
  }
}
