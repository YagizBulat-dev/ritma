import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/utils/date_utils.dart';
import '../../data/models/habit.dart';
import '../../domain/consistency_score_calculator.dart';
import '../cubit/habits_cubit.dart';
import '../cubit/habits_state.dart';
import '../widgets/habit_heatmap.dart';
import 'habit_form_screen.dart';

class HabitDetailScreen extends StatelessWidget {
  const HabitDetailScreen({super.key, required this.habit});
  final Habit habit;
  @override
  Widget build(BuildContext context) => BlocBuilder<HabitsCubit, HabitsState>(
    builder: (context, state) {
      final habitCheckIns = state.checkIns
          .where((c) => c.habitId == habit.id && c.isCompleted)
          .toList();
      final checks = habitCheckIns.map((c) => c.date);
      final referenceDay = today();
      final score = calculateConsistencyScore(habitCheckIns, referenceDay);
      return Scaffold(
        appBar: AppBar(
          title: Text(habit.name),
          actions: [
            IconButton(
              tooltip: 'Alışkanlığı düzenle',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => HabitFormScreen(habit: habit),
                ),
              ),
            ),
            IconButton(
              tooltip: habit.archived
                  ? 'Alışkanlığı geri getir'
                  : 'Alışkanlığı arşivle',
              icon: Icon(
                habit.archived
                    ? Icons.unarchive_outlined
                    : Icons.archive_outlined,
              ),
              onPressed: () async {
                final shouldArchive = await _confirmArchive(context, habit);
                if (shouldArchive != true || !context.mounted) return;
                final cubit = context.read<HabitsCubit>();
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await cubit.archive(habit, archived: !habit.archived);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  _showUndoArchive(
                    messenger,
                    cubit,
                    habit,
                    archived: !habit.archived,
                  );
                } catch (_) {
                  if (context.mounted) {
                    _showMessage(
                      messenger,
                      'Alışkanlık güncellenemedi. Lütfen tekrar dene.',
                    );
                  }
                }
              },
            ),
            IconButton(
              tooltip: 'Alışkanlığı sil',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final shouldDelete = await _confirmDelete(context, habit.name);
                if (shouldDelete != true || !context.mounted) return;
                final cubit = context.read<HabitsCubit>();
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await cubit.delete(habit.id);
                  if (context.mounted) {
                    Navigator.pop(context);
                    _showMessage(messenger, 'Alışkanlık silindi.');
                  }
                } catch (_) {
                  if (context.mounted) {
                    _showMessage(
                      messenger,
                      'Alışkanlık silinemedi. Lütfen tekrar dene.',
                    );
                  }
                }
              },
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (habit.description.isNotEmpty) Text(habit.description),
            const SizedBox(height: 24),
            Text(
              'Son 30 gün tutarlılığı',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '%${(score * 100).round()}',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            const Text('Son 12 hafta'),
            const SizedBox(height: 12),
            HabitHeatmap(completedDates: checks, referenceDate: referenceDay),
          ],
        ),
      );
    },
  );
}

Future<bool?> _confirmArchive(BuildContext context, Habit habit) =>
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          habit.archived
              ? 'Alışkanlık geri getirilsin mi?'
              : 'Alışkanlık arşivlensin mi?',
        ),
        content: Text(
          habit.archived
              ? 'Alışkanlık yeniden günlük listene eklenir.'
              : 'Günlük listenden kaldırılır; dilediğinde geri getirebilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(habit.archived ? 'Geri getir' : 'Arşivle'),
          ),
        ],
      ),
    );

Future<bool?> _confirmDelete(BuildContext context, String habitName) =>
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Alışkanlık silinsin mi?'),
        content: Text(
          '“$habitName” kalıcı olarak silinir. Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

void _showUndoArchive(
  ScaffoldMessengerState messenger,
  HabitsCubit cubit,
  Habit habit, {
  required bool archived,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          archived ? 'Alışkanlık arşivlendi.' : 'Alışkanlık geri getirildi.',
        ),
        action: SnackBarAction(
          label: 'Geri al',
          onPressed: () async {
            try {
              await cubit.archive(habit, archived: !archived);
            } catch (_) {
              _showMessage(
                messenger,
                'Geri alma tamamlanamadı. Lütfen tekrar dene.',
              );
            }
          },
        ),
      ),
    );
}

void _showMessage(ScaffoldMessengerState messenger, String message) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
