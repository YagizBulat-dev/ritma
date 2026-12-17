import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/habits_state.dart';
import '../cubit/habits_cubit.dart';
import 'habit_detail_screen.dart';
import 'habit_form_screen.dart';

class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Alışkanlıklar')),
    body: BlocBuilder<HabitsCubit, HabitsState>(
      builder: (context, state) {
        if (state.status == HabitsStatus.loading) {
          return Center(
            child: Semantics(
              label: 'Alışkanlıklar yükleniyor',
              child: const CircularProgressIndicator(),
            ),
          );
        }
        if (state.status == HabitsStatus.failure) {
          return _LoadFailure(message: state.message);
        }
        final habits = state.habits.where((habit) => !habit.archived).toList();
        if (habits.isEmpty) return const _EmptyHabits();
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: habits.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final habit = habits[index];
            return Card(
              child: ListTile(
                title: Text(
                  habit.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  habit.weekdays.length == 7
                      ? 'Her gün'
                      : '${habit.weekdays.length} gün / hafta',
                ),
                trailing: const ExcludeSemantics(
                  child: Icon(Icons.chevron_right),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HabitDetailScreen(habit: habit),
                  ),
                ),
              ),
            );
          },
        );
      },
    ),
    floatingActionButton: FloatingActionButton(
      heroTag: 'habits_add_habit',
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const HabitFormScreen()),
      ),
      tooltip: 'Alışkanlık ekle',
      child: const Icon(Icons.add),
    ),
  );
}

class _EmptyHabits extends StatelessWidget {
  const _EmptyHabits();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.waves_outlined, size: 48),
          const SizedBox(height: 16),
          Text(
            'Henüz bir alışkanlık yok.',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'İstersen küçük bir adımla başlayabilirsin.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({this.message});
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 48),
          const SizedBox(height: 16),
          Text(message ?? 'Şu an yükleyemedik.', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => context.read<HabitsCubit>().retry(),
            icon: const Icon(Icons.refresh),
            label: const Text('Tekrar dene'),
          ),
        ],
      ),
    ),
  );
}
