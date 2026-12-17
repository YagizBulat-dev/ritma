import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/widgets/waveform_motif.dart';
import '../../../../core/utils/date_utils.dart';
import '../../data/models/check_in.dart';
import '../../data/models/habit.dart';
import '../../domain/habit_validators.dart';
import '../cubit/habits_cubit.dart';
import '../cubit/habits_state.dart';
import '../widgets/check_in_button.dart';
import 'habit_form_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final referenceDay = today();
    return Scaffold(
      appBar: AppBar(title: const Text('Bugün')),
      body: BlocBuilder<HabitsCubit, HabitsState>(
        builder: (context, state) {
          final habits = state.habits
              .where(
                (habit) => !habit.archived && habit.isScheduledOn(referenceDay),
              )
              .toList();
          if (state.status == HabitsStatus.loading) {
            return Center(
              child: Semantics(
                label: 'Bugünün alışkanlıkları yükleniyor',
                child: const CircularProgressIndicator(),
              ),
            );
          }
          if (state.status == HabitsStatus.failure) {
            return _LoadFailure(message: state.message);
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Bugünün ritmi',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                habits.isEmpty
                    ? 'Bugün kendine alan açabilirsin.'
                    : _progressMessage(
                        habits
                            .where(
                              (habit) => state.isDone(habit.id, referenceDay),
                            )
                            .length,
                        habits.length,
                      ),
              ),
              const WaveformMotif(height: 42),
              if (habits.isEmpty)
                _Empty(
                  onCreate: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const HabitFormScreen()),
                  ),
                )
              else ...[
                _DailyReflection(
                  checkIns: state.checkIns,
                  habits: habits,
                  referenceDay: referenceDay,
                ),
                ...habits.map((habit) {
                  final checkIn = state.checkInFor(habit.id, referenceDay);
                  return Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          title: Text(
                            habit.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: habit.description.isEmpty
                              ? null
                              : Text(
                                  habit.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          trailing: CheckInButton(
                            checked: state.isDone(habit.id, referenceDay),
                            onTap: () async {
                              try {
                                await context.read<HabitsCubit>().toggle(
                                  habit.id,
                                  referenceDay,
                                );
                              } catch (_) {
                                if (context.mounted) {
                                  _showMessage(
                                    context,
                                    'İşaretleme kaydedilemedi. Lütfen tekrar dene.',
                                  );
                                }
                              }
                            },
                          ),
                        ),
                        if (checkIn?.note.isNotEmpty ?? false)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                            child: Text(
                              checkIn!.note,
                              key: ValueKey('note-${habit.id}'),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                          child: TextButton.icon(
                            key: ValueKey('edit-note-${habit.id}'),
                            onPressed: () => _openNoteSheet(
                              context,
                              habit: habit,
                              referenceDay: referenceDay,
                              initialNote: checkIn?.note ?? '',
                            ),
                            icon: Icon(
                              checkIn?.note.isNotEmpty ?? false
                                  ? Icons.edit_note_outlined
                                  : Icons.note_add_outlined,
                            ),
                            label: Text(
                              checkIn?.note.isNotEmpty ?? false
                                  ? 'Günün notunu düzenle'
                                  : 'Güne kısa bir not bırak',
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'today_add_habit',
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const HabitFormScreen()),
        ),
        tooltip: 'Alışkanlık ekle',
        child: const Icon(Icons.add),
      ),
    );
  }
}

String _progressMessage(int completed, int total) {
  if (completed == total) {
    return 'Bugünün planı tamamlandı. Kalan zaman sana ait.';
  }
  if (completed == 0) {
    return '$total küçük adım burada; uygun olduğunda birini seçebilirsin.';
  }
  return '$completed/$total tamamlandı. Kendi hızında devam edebilirsin.';
}

class _DailyReflection extends StatelessWidget {
  const _DailyReflection({
    required this.checkIns,
    required this.habits,
    required this.referenceDay,
  });

  final List<CheckIn> checkIns;
  final List<Habit> habits;
  final DateTime referenceDay;

  @override
  Widget build(BuildContext context) {
    final habitIds = habits.map((habit) => habit.id).toSet();
    final notes = checkIns
        .where(
          (checkIn) =>
              habitIds.contains(checkIn.habitId) &&
              dateKey(checkIn.date) == dateKey(referenceDay) &&
              checkIn.note.isNotEmpty,
        )
        .map((checkIn) => checkIn.note)
        .toList();
    final completed = habits
        .where(
          (habit) => checkIns.any(
            (checkIn) =>
                checkIn.habitId == habit.id &&
                checkIn.isCompleted &&
                dateKey(checkIn.date) == dateKey(referenceDay),
          ),
        )
        .length;
    final text = notes.isNotEmpty
        ? notes.join('\n')
        : completed == habits.length
        ? 'Bugün için küçük bir not bırakmış olsan da olmasan da, bu yeterli.'
        : completed == 0
        ? 'Bugün henüz işaretleme yok. Ritmini sonra da bulabilirsin.'
        : 'Birazı oldu; günün geri kalanı için acele yok.';
    return Card(
      child: Semantics(
        label: 'Günün yansıması. $text',
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Günün yansıması',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(text),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _openNoteSheet(
  BuildContext context, {
  required Habit habit,
  required DateTime referenceDay,
  required String initialNote,
}) async {
  final cubit = context.read<HabitsCubit>();
  final controller = TextEditingController(text: initialNote);
  final formKey = GlobalKey<FormState>();
  var saving = false;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setSheetState) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Günün yansıması',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                '${habit.name} için aklında kalan küçük bir şeyi yazabilirsin.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('check-in-note-field'),
                controller: controller,
                autofocus: true,
                enabled: !saving,
                maxLength: HabitValidators.checkInNoteMaxLength,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Kısa not (opsiyonel)',
                  hintText: 'Bugün nasıl geçti?',
                  alignLabelWithHint: true,
                ),
                validator: HabitValidators.validateNote,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: saving
                        ? null
                        : () => Navigator.pop(sheetContext),
                    child: const Text('Vazgeç'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('save-check-in-note'),
                    onPressed: saving
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;
                            setSheetState(() => saving = true);
                            try {
                              await cubit.saveNote(
                                habitId: habit.id,
                                date: referenceDay,
                                note: controller.text,
                              );
                              if (sheetContext.mounted) {
                                Navigator.pop(sheetContext);
                              }
                            } catch (_) {
                              if (sheetContext.mounted) {
                                setSheetState(() => saving = false);
                                _showMessage(
                                  sheetContext,
                                  'Not kaydedilemedi. Biraz sonra tekrar deneyebilirsin.',
                                );
                              }
                            }
                          },
                    child: saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Kaydet'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onCreate});
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 70),
    child: Column(
      children: [
        const Icon(Icons.waves, size: 52),
        const SizedBox(height: 16),
        Text(
          'Bugün için planlı bir alışkanlık yok.',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: onCreate,
          child: const Text('Alışkanlık oluştur'),
        ),
      ],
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
          Text(
            message ?? 'Bugünün ritmini şu an yükleyemedik.',
            textAlign: TextAlign.center,
          ),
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

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
