import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../data/models/activity_record.dart';
import '../../data/models/activity_type.dart';
import '../activity_formatters.dart';
import '../activity_type_icons.dart';

/// Kaydedilmiş bir aktivitenin yeniden kullanılabilir liste satırı.
///
/// Hem "Aktiviteler" sekmesinde hem de ana sayfadaki "Son Aktiviteler"
/// listesinde kullanılır. Dokunulunca [onTap] (detay navigasyonu) tetiklenir.
class ActivityListTile extends StatelessWidget {
  const ActivityListTile({super.key, required this.record, this.onTap});

  final ActivityRecord record;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = record.title?.trim().isNotEmpty == true
        ? record.title!.trim()
        : record.type.label;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.teal.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            activityTypeIcon(record.type),
            color: AppColors.teal,
            size: 24,
          ),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          formatActivityDateTime(record.startedAt),
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatDistanceMeters(record.distanceMeters),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
            Text(
              formatActivityDuration(record.duration),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
