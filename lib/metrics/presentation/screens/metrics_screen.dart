import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../activity/bloc/activity_cubit.dart';
import '../../../activity/bloc/activity_state.dart';
import '../../../activity/data/models/activity_record.dart';
import '../../../activity/data/models/activity_type.dart';
import '../../../activity/presentation/activity_formatters.dart';
import '../../../activity/presentation/activity_type_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_views.dart';
import '../../../core/widgets/waveform_motif.dart';
import '../../../metrics/calculators/chart_data_calculator.dart';
import '../../../metrics/calculators/summary_calculator.dart';
import '../../../metrics/calculators/type_summary_calculator.dart';
import '../../../metrics/models/activity_summary.dart';
import '../../../metrics/models/type_activity_summary.dart';

/// Metrikler sekmesi: haftalık / aylık tab geçişi, aktivite sayısı, mesafe,
/// süre, tür bazlı özet ve sade chartlar.
///
/// Tüm hesaplamalar saf hesaplayıcılar ([SummaryCalculator],
/// [TypeSummaryCalculator], [ChartDataCalculator]) ile yapılır; veri
/// [ActivityCubit]'in canlı listesinden gelir.
class MetricsScreen extends StatefulWidget {
  const MetricsScreen({super.key});

  @override
  State<MetricsScreen> createState() => _MetricsScreenState();
}

class _MetricsScreenState extends State<MetricsScreen> {
  bool _isMonthly = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Metrikler')),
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
            return _MetricsBody(
              records: state.activities,
              isMonthly: _isMonthly,
              onPeriodChanged: (value) => setState(() => _isMonthly = value),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _MetricsBody extends StatelessWidget {
  const _MetricsBody({
    required this.records,
    required this.isMonthly,
    required this.onPeriodChanged,
  });

  final List<ActivityRecord> records;
  final bool isMonthly;
  final ValueChanged<bool> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    final referenceDate = DateTime.now();
    final summary = isMonthly
        ? calculateMonthlySummary(records, referenceDate: referenceDate)
        : calculateWeeklySummary(records, referenceDate: referenceDate);
    final typeSummary = calculateTypeSummary(
      records,
      from: summary.from,
      to: summary.to,
    );
    final daySeries = buildDaySeries(summary);

    return RefreshIndicator(
      onRefresh: () => context.read<ActivityCubit>().refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const WaveformMotif(),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Haftalık')),
              ButtonSegment(value: true, label: Text('Aylık')),
            ],
            selected: {isMonthly},
            onSelectionChanged: (selection) => onPeriodChanged(selection.first),
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.comfortable),
          ),
          const SizedBox(height: 16),
          if (summary.activityCount == 0)
            const EmptyStateView(
              icon: Icons.insights_outlined,
              title: 'Bu dönemde veri yok',
              message:
                  'Bu dönemde kayıtlı aktivite bulunmuyor. Yeni bir aktivite '
                  'kaydettiğinde metriklerin burada toplanır.',
            )
          else ...[
            _SummaryRow(summary: summary),
            const SizedBox(height: 20),
            _SectionTitle('Günlük Mesafe'),
            const SizedBox(height: 8),
            _DistanceHeatmap(series: daySeries, isMonthly: isMonthly),
            const SizedBox(height: 20),
            _SectionTitle('Tür Bazlı Özet'),
            const SizedBox(height: 8),
            _TypeBreakdownCard(typeSummary: typeSummary),
          ],
        ],
      ),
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

// ---------------------------------------------------------------------------
// Üst özet satırı
// ---------------------------------------------------------------------------

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.summary});

  final ActivitySummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                _stat(context, 'AKTİVİTE', '${summary.activityCount}'),
                _divider(context),
                _stat(
                  context,
                  'MESAFE',
                  formatDistanceMeters(summary.totalDistanceMeters),
                ),
                _divider(context),
                _stat(
                  context,
                  'SÜRE',
                  formatActivityDuration(summary.totalDuration),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${summary.activeDayCount} aktif gün · '
                '${formatCalories(summary.totalCalories)} yakıldı',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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

  Widget _divider(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: Theme.of(
        context,
      ).colorScheme.outlineVariant.withValues(alpha: 0.6),
    );
  }
}

// ---------------------------------------------------------------------------
// Günlük mesafe chartı
// ---------------------------------------------------------------------------

class _DistanceHeatmap extends StatelessWidget {
  const _DistanceHeatmap({required this.series, required this.isMonthly});

  final List<DayMetricPoint> series;
  final bool isMonthly;

  @override
  Widget build(BuildContext context) {
    final maxMeters = series.fold<double>(0, (max, p) {
      final d = p.distanceMeters;
      return d > max ? d : max;
    });
    final scale = AppColors.heatScale(Theme.of(context).brightness);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: series.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                crossAxisSpacing: 7,
                mainAxisSpacing: 7,
                childAspectRatio: isMonthly ? 1 : 0.88,
              ),
              itemBuilder: (context, index) {
                final point = series[index];
                final ratio = maxMeters == 0
                    ? 0.0
                    : point.distanceMeters / maxMeters;
                final level = point.distanceMeters == 0
                    ? 0
                    : (1 + (ratio * (scale.length - 2)).floor()).clamp(
                        1,
                        scale.length - 1,
                      );
                return Tooltip(
                  message:
                      '${point.date.day} ${_monthLabel(point.date.month)} · '
                      '${formatDistanceMeters(point.distanceMeters)} · '
                      '${formatActivityDuration(point.duration)}',
                  child: Container(
                    decoration: BoxDecoration(
                      color: scale[level],
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${point.date.day}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: _heatmapLabelColor(scale[level]),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Sakin', style: Theme.of(context).textTheme.bodySmall),
                const Spacer(),
                for (final color in scale) ...[
                  Container(
                    width: 18,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Text('Yoğun', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _monthLabel(int month) {
    const labels = [
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara',
    ];
    return labels[month - 1];
  }

  /// Siyah veya beyaz arasından en yüksek kontrastlı olanı seçer.
  /// Bu seçim, heatmap ölçeğindeki her teal tonu için en az 4.5:1 kontrast
  /// sağlar.
  static Color _heatmapLabelColor(Color background) {
    return background.computeLuminance() > 0.179 ? Colors.black : Colors.white;
  }
}

// ---------------------------------------------------------------------------
// Tür bazlı özet
// ---------------------------------------------------------------------------

class _TypeBreakdownCard extends StatelessWidget {
  const _TypeBreakdownCard({required this.typeSummary});

  final TypeActivitySummary typeSummary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = typeSummary.sortedByDistance;
    final maxDistance = entries.fold<double>(
      0,
      (max, e) => e.distanceMeters > max ? e.distanceMeters : max,
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (final entry in entries) ...[
              Row(
                children: [
                  Icon(
                    activityTypeIcon(entry.type),
                    size: 20,
                    color: AppColors.teal,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      entry.type.label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${entry.count}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'aktivite',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: maxDistance == 0
                      ? 0
                      : entry.distanceMeters / maxDistance,
                  minHeight: 8,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: AppColors.teal,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    formatDistanceMeters(entry.distanceMeters),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatActivityDuration(entry.duration),
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (entry != entries.last) const SizedBox(height: 14),
            ],
          ],
        ),
      ),
    );
  }
}
