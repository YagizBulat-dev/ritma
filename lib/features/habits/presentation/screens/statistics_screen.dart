import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/habits_state.dart';
import '../cubit/habits_cubit.dart';
import '../../domain/consistency_score_calculator.dart';
import '../../../../core/utils/date_utils.dart';
import '../../data/models/check_in.dart';
import '../../data/models/habit.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('İstatistikler')),
    body: BlocBuilder<HabitsCubit, HabitsState>(
      builder: (context, state) {
        final referenceDay = today();
        final habits = state.habits.where((habit) => !habit.archived).toList();
        final spots = habits.asMap().entries.map((entry) {
          final habit = entry.value;
          final score = calculateConsistencyScore(
            state.checkIns.where((c) => c.habitId == habit.id).toList(),
            referenceDay,
          );
          return BarChartGroupData(
            x: entry.key,
            barRods: [
              BarChartRodData(
                toY: score * 100,
                color: Theme.of(context).colorScheme.primary,
                width: 18,
                borderRadius: BorderRadius.circular(5),
              ),
            ],
          );
        }).toList();
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              '30 günlük tutarlılık',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 28),
            SizedBox(
              height: 260,
              child: habits.isEmpty
                  ? const Center(
                      child: Text(
                        'Henüz bakılacak bir alışkanlık yok. İstersen küçük bir adımla başlayabilirsin.',
                        textAlign: TextAlign.center,
                      ),
                    )
                  : Semantics(
                      label: _chartDescription(
                        habits,
                        state.checkIns,
                        referenceDay,
                      ),
                      child: ExcludeSemantics(
                        child: BarChart(
                          BarChartData(
                            maxY: 100,
                            barGroups: spots,
                            borderData: FlBorderData(show: false),
                            gridData: const FlGridData(show: false),
                            titlesData: const FlTitlesData(
                              topTitles: AxisTitles(),
                              rightTitles: AxisTitles(),
                              bottomTitles: AxisTitles(),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 38,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
    ),
  );
}

String _chartDescription(
  List<Habit> habits,
  List<CheckIn> checkIns,
  DateTime referenceDay,
) {
  final summaries = habits.map((habit) {
    final score = calculateConsistencyScore(
      checkIns.where((checkIn) => checkIn.habitId == habit.id).toList(),
      referenceDay,
    );
    return '${habit.name}: yüzde ${(score * 100).round()}';
  });
  return 'Son 30 gün tutarlılık grafiği. ${summaries.join(', ')}.';
}
