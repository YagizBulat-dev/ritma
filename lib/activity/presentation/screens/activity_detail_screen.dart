import 'package:flutter/material.dart';

import '../../data/models/activity_record.dart';
import '../../data/models/activity_type.dart';
import '../activity_formatters.dart';
import '../widgets/activity_map_view.dart';
import '../widgets/activity_metrics_view.dart';

/// Kaydedilmiş bir aktivitenin detay ekranı.
///
/// Rota polyline + başlangıç/bitiş markerları (flutter_map / OpenStreetMap) ve
/// özet istatistikler gösterir. Rota boş ya da tek noktalıysa harita crash
/// üretmez ([ActivityMapView] güvenli yer tutucu gösterir); kayıt hiç nokta
/// içermiyorsa metrikler de `—` / 0 ile render edilir.
class ActivityDetailScreen extends StatelessWidget {
  const ActivityDetailScreen({super.key, required this.record});

  final ActivityRecord record;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(record.type.label),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                formatActivityDateTime(record.startedAt),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SizedBox(
            height: 240,
            child: ActivityMapView(
              points: record.points,
              fitMode: ActivityMapFitMode.fitBounds,
              showStartEndMarkers: true,
              placeholderMessage: 'Bu aktivitenin rota verisi yok',
            ),
          ),
          if (record.pointsSampled) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Rota çok uzun olduğu için örneklenerek saklandı; '
                        'çizim yaklaşıktır.',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          ActivityMetricsView(
            type: record.type,
            duration: record.duration,
            distanceMeters: record.distanceMeters,
            avgSpeedKmh: record.avgSpeedKmh,
            avgPaceSecondsPerKm: record.avgPaceSecondsPerKm,
            calories: record.calories,
            maxSpeedKmh: record.maxSpeedKmh,
          ),
          const SizedBox(height: 12),
          _InfoCard(record: record),
          if (record.note != null && record.note!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.notes,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'NOT',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(record.note!, style: const TextStyle(fontSize: 14)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.record});

  final ActivityRecord record;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            _row(
              scheme,
              Icons.event_outlined,
              'Tarih',
              formatActivityDateTime(record.startedAt),
            ),
            const Divider(height: 18),
            _row(
              scheme,
              Icons.timer_outlined,
              'Bitiş',
              formatActivityDateTime(record.endedAt),
            ),
            const Divider(height: 18),
            _row(scheme, Icons.flag_outlined, 'Tür', record.type.label),
            if (record.points.isEmpty) ...[
              const Divider(height: 18),
              _row(
                scheme,
                Icons.route_outlined,
                'Rota',
                'GPS noktası kaydedilmemiş',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(ColorScheme scheme, IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
      ],
    );
  }
}
