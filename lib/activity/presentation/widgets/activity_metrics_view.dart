import 'package:flutter/material.dart';

import '../../data/models/activity_type.dart';
import '../activity_formatters.dart';

/// Aktivite özet metriklerini gösteren yeniden kullanılabilir kart.
///
/// Koşuda ortalama temposu, yürüyüş/bisiklette ortalama hızı öne çıkarır.
/// Hem stop sonrası özet ekranında hem de aktivite detayında kullanılır.
class ActivityMetricsView extends StatelessWidget {
  const ActivityMetricsView({
    super.key,
    required this.type,
    required this.duration,
    required this.distanceMeters,
    required this.avgSpeedKmh,
    required this.calories,
    this.avgPaceSecondsPerKm,
    this.maxSpeedKmh,
  });

  final ActivityType type;
  final Duration duration;
  final double distanceMeters;
  final double avgSpeedKmh;
  final double calories;
  final double? avgPaceSecondsPerKm;
  final double? maxSpeedKmh;

  @override
  Widget build(BuildContext context) {
    final isRun = type == ActivityType.run;
    final tiles = <_MetricTileData>[
      _MetricTileData(label: 'SÜRE', value: formatActivityDuration(duration)),
      _MetricTileData(
        label: 'MESAFE',
        value: formatDistanceMeters(distanceMeters),
      ),
      _MetricTileData(
        label: isRun ? 'TEMPO' : 'HIZ',
        value: isRun
            ? formatPaceCompact(avgPaceSecondsPerKm)
            : formatSpeedKmh(avgSpeedKmh),
        sublabel: isRun ? 'dk/km' : null,
      ),
      _MetricTileData(label: 'KALORİ', value: formatCalories(calories)),
      if (maxSpeedKmh != null && maxSpeedKmh! > 0)
        _MetricTileData(label: 'MAKS HIZ', value: formatSpeedKmh(maxSpeedKmh)),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _chunkRows(tiles),
        ),
      ),
    );
  }

  List<Widget> _chunkRows(List<_MetricTileData> tiles) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      final first = tiles[i];
      final second = i + 1 < tiles.length ? tiles[i + 1] : null;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _MetricTile(data: first)),
            if (second != null) ...[
              const SizedBox(width: 12),
              Expanded(child: _MetricTile(data: second)),
            ] else
              const SizedBox(width: 12),
          ],
        ),
      );
      if (i + 2 < tiles.length) rows.add(const SizedBox(height: 18));
    }
    return rows;
  }
}

class _MetricTileData {
  const _MetricTileData({
    required this.label,
    required this.value,
    this.sublabel,
  });

  final String label;
  final String value;
  final String? sublabel;
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.data});

  final _MetricTileData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          data.label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          data.value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        if (data.sublabel != null)
          Text(
            data.sublabel!,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
      ],
    );
  }
}
