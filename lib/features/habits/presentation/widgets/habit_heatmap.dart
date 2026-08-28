import 'package:flutter/material.dart';
import '../../../../core/utils/date_utils.dart';

class HabitHeatmap extends StatelessWidget {
  const HabitHeatmap({
    super.key,
    required this.completedDates,
    this.days = 84,
    this.referenceDate,
  });
  final Iterable<DateTime> completedDates;
  final int days;
  final DateTime? referenceDate;
  @override
  Widget build(BuildContext context) {
    final done = completedDates.map(dateKey).toSet();
    final referenceDay = today(referenceDate);
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: List.generate(days, (index) {
        final date = addDays(referenceDay, index - days + 1);
        final checked = done.contains(dateKey(date));
        final dateLabel = dateKey(date);
        return Semantics(
          label: '$dateLabel, ${checked ? 'tamamlandı' : 'tamamlanmadı'}',
          checked: checked,
          child: Tooltip(
            message: dateLabel,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: checked
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        );
      }),
    );
  }
}
