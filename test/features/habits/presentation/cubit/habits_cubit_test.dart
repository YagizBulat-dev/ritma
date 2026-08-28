import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/features/habits/data/models/check_in.dart';
import 'package:ritma/features/habits/data/models/habit.dart';
import 'package:ritma/features/habits/data/repositories/habit_repository.dart';
import 'package:ritma/features/habits/presentation/cubit/habits_cubit.dart';
import 'package:ritma/features/habits/presentation/cubit/habits_state.dart';

class _FakeHabitGateway implements HabitGateway {
  final habits = StreamController<List<Habit>>.broadcast();
  final checkIns = StreamController<List<CheckIn>>.broadcast();
  ({String userId, String habitId, DateTime date, String note})? savedNote;
  Object? noteFailure;

  @override
  Stream<List<Habit>> watchHabits(String userId) => habits.stream;

  @override
  Stream<List<CheckIn>> watchCheckIns(String userId) => checkIns.stream;

  @override
  Future<void> deleteHabit({
    required String userId,
    required String id,
  }) async {}

  @override
  Future<void> saveHabit(Habit habit) async {}

  @override
  Future<void> toggleCheckIn({
    required String userId,
    required String habitId,
    required DateTime date,
  }) async {}

  @override
  Future<void> updateCheckInNote({
    required String userId,
    required String habitId,
    required DateTime date,
    required String note,
  }) async {
    if (noteFailure case final failure?) throw failure;
    savedNote = (userId: userId, habitId: habitId, date: date, note: note);
  }

  Future<void> close() async {
    await habits.close();
    await checkIns.close();
  }
}

void main() {
  late _FakeHabitGateway production;
  late _FakeHabitGateway development;
  late HabitsCubit cubit;

  setUp(() {
    production = _FakeHabitGateway();
    development = _FakeHabitGateway();
    cubit = HabitsCubit(production, development);
  });

  tearDown(() async {
    await cubit.close();
    await production.close();
    await development.close();
  });

  test(
    'bir stream failure verdikten sonra diğer stream success ile hatayı ezmez',
    () async {
      await cubit.watch(userId: 'user', development: false);

      production.habits.addError(Exception('habits failed'));
      await pumpEventQueue();
      expect(cubit.state.status, HabitsStatus.failure);
      expect(cubit.state.message, 'Alışkanlıklar yüklenemedi.');

      production.checkIns.add(const []);
      await pumpEventQueue();
      expect(cubit.state.status, HabitsStatus.failure);
      expect(cubit.state.message, 'Alışkanlıklar yüklenemedi.');
    },
  );

  test('saveNote notu trim eder ve aktif depoya yollar', () async {
    await cubit.watch(userId: 'user', development: false);

    await cubit.saveNote(
      habitId: 'habit',
      date: DateTime(2026, 8, 14),
      note: '  Sakin bir gündü.  ',
    );

    expect(production.savedNote?.note, 'Sakin bir gündü.');
    expect(production.savedNote?.userId, 'user');
  });

  test(
    'saveNote 280 karakter sınırını depo çağrısından önce uygular',
    () async {
      await cubit.watch(userId: 'user', development: false);

      await expectLater(
        cubit.saveNote(
          habitId: 'habit',
          date: DateTime(2026, 8, 14),
          note: 'a' * 281,
        ),
        throwsArgumentError,
      );
      expect(production.savedNote, isNull);
    },
  );

  test('saveNote depo hatasında sakin hata durumunu yayınlar', () async {
    await cubit.watch(userId: 'user', development: false);
    production.noteFailure = StateError('write failed');

    await expectLater(
      cubit.saveNote(
        habitId: 'habit',
        date: DateTime(2026, 8, 14),
        note: 'Kısa not',
      ),
      throwsStateError,
    );

    expect(cubit.state.status, HabitsStatus.failure);
    expect(cubit.state.message, 'Günün notu kaydedilemedi.');
  });

  test('kaydetmeden önce adı, tekrar günlerini ve yinelenen adı doğrular', () {
    final existing = Habit(
      id: 'existing',
      userId: 'user',
      name: '  Su iç  ',
      createdAt: DateTime(2026, 8, 14),
    );

    expect(
      HabitsCubit.validateHabit(
        name: '   ',
        frequency: HabitFrequency.daily,
        weekdays: const [1, 2, 3, 4, 5, 6, 7],
        existingHabits: [existing],
      ),
      isNotNull,
    );
    expect(
      HabitsCubit.validateHabit(
        name: 'su İÇ',
        frequency: HabitFrequency.daily,
        weekdays: const [1, 2, 3, 4, 5, 6, 7],
        existingHabits: [existing],
      ),
      isNotNull,
    );
    expect(
      HabitsCubit.validateHabit(
        name: 'Oku',
        frequency: HabitFrequency.weekdays,
        weekdays: const [1, 2, 3],
        existingHabits: const [],
      ),
      isNotNull,
    );
  });

  test(
    'retry sticky stream failure durumunu temizler ve yeniden başarıya geçer',
    () async {
      await cubit.watch(userId: 'user', development: false);
      production.checkIns.addError(Exception('check-ins failed'));
      await pumpEventQueue();
      expect(cubit.state.status, HabitsStatus.failure);

      await cubit.retry();
      expect(cubit.state.status, HabitsStatus.loading);

      production.habits.add(const []);
      production.checkIns.add(const []);
      await pumpEventQueue();
      expect(cubit.state.status, HabitsStatus.success);
      expect(cubit.state.message, isNull);
    },
  );
}
