import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/models/habit.dart';
import '../../domain/habit_validators.dart';
import '../cubit/habits_cubit.dart';

class HabitFormScreen extends StatefulWidget {
  const HabitFormScreen({super.key, this.habit});
  final Habit? habit;
  @override
  State<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends State<HabitFormScreen> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late Set<int> _days;
  late HabitFrequency _frequency;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.habit?.name);
    _description = TextEditingController(text: widget.habit?.description);
    _days = {...?widget.habit?.weekdays};
    if (_days.isEmpty) _days = {1, 2, 3, 4, 5, 6, 7};
    _frequency = widget.habit?.frequency ?? HabitFrequency.daily;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await context.read<HabitsCubit>().save(
        id: widget.habit?.id,
        name: _name.text,
        description: _description.text,
        frequency: _frequency,
        weekdays: _days.toList()..sort(),
        createdAt: widget.habit?.createdAt,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kaydedilemedi. Lütfen tekrar dene.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const names = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.habit == null ? 'Alışkanlık oluştur' : 'Alışkanlığı düzenle',
        ),
      ),
      body: Form(
        key: _key,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Ad'),
              maxLength: HabitValidators.habitNameMaxLength,
              textCapitalization: TextCapitalization.sentences,
              validator: (value) => HabitsCubit.validateHabit(
                id: widget.habit?.id,
                name: value?.trim() ?? '',
                frequency: _frequency,
                weekdays: _days.toList(),
                existingHabits: context.read<HabitsCubit>().state.habits,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Açıklama'),
              maxLines: 3,
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<HabitFrequency>(
              key: ValueKey(_frequency),
              initialValue: _frequency,
              decoration: const InputDecoration(labelText: 'Sıklık'),
              items: const [
                DropdownMenuItem(
                  value: HabitFrequency.daily,
                  child: Text('Her gün'),
                ),
                DropdownMenuItem(
                  value: HabitFrequency.weekdays,
                  child: Text('Hafta içi'),
                ),
                DropdownMenuItem(
                  value: HabitFrequency.custom,
                  child: Text('Seçtiğim günler'),
                ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() {
                      _frequency = value!;
                      _days = switch (_frequency) {
                        HabitFrequency.daily => {1, 2, 3, 4, 5, 6, 7},
                        HabitFrequency.weekdays => {1, 2, 3, 4, 5},
                        HabitFrequency.custom => _days,
                      };
                    }),
            ),
            const SizedBox(height: 20),
            Text(
              'Tekrar günleri',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 7,
              children: List.generate(
                7,
                (i) => FilterChip(
                  label: Text(names[i]),
                  selected: _days.contains(i + 1),
                  onSelected: _saving || _frequency != HabitFrequency.custom
                      ? null
                      : (selected) => setState(
                          () =>
                              selected ? _days.add(i + 1) : _days.remove(i + 1),
                        ),
                ),
              ),
            ),
            if (_frequency != HabitFrequency.custom)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _frequency == HabitFrequency.daily
                      ? 'Her gün seçili tutulur.'
                      : 'Hafta içi günleri seçili tutulur.',
                ),
              ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}
