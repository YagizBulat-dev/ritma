import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/core/utils/date_utils.dart';
import 'package:ritma/features/habits/data/models/habit.dart';
import 'package:ritma/features/habits/data/repositories/dev_habit_repository.dart';
import 'package:ritma/features/habits/presentation/cubit/habits_cubit.dart';
import 'package:ritma/features/habits/presentation/screens/today_screen.dart';

void main() {
  testWidgets('Today ekranı boş geçen gün için not ekleyip düzenler', (
    tester,
  ) async {
    final repository = DevHabitRepository();
    final cubit = HabitsCubit(repository, repository);
    final day = today();
    final habit = Habit(
      id: 'habit',
      userId: 'user',
      name: 'Nefes molası',
      createdAt: day,
    );
    await repository.saveHabit(habit);
    await cubit.watch(userId: 'user', development: true);

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(value: cubit, child: const TodayScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('edit-note-habit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.byKey(const ValueKey('check-in-note-field')),
      '  Kendime alan açtım.  ',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-check-in-note')),
    );
    await tester.tap(find.byKey(const ValueKey('save-check-in-note')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Kendime alan açtım.'), findsWidgets);
    final checkIn = cubit.state.checkInFor('habit', day);
    expect(checkIn?.note, 'Kendime alan açtım.');
    expect(checkIn?.isCompleted, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('note alanı ortak 280 karakter sınırını gösterir', (
    tester,
  ) async {
    final repository = DevHabitRepository();
    final cubit = HabitsCubit(repository, repository);
    await repository.saveHabit(
      Habit(id: 'habit', userId: 'user', name: 'Oku', createdAt: today()),
    );
    await cubit.watch(userId: 'user', development: true);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(value: cubit, child: const TodayScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('edit-note-habit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final field = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('check-in-note-field')),
        matching: find.byType(TextField),
      ),
    );
    expect(field.maxLength, 280);

    await tester.tap(find.text('Vazgeç'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
