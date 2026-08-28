import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/core/utils/date_utils.dart';
import 'package:ritma/features/habits/data/models/habit.dart';
import 'package:ritma/features/habits/data/repositories/dev_habit_repository.dart';

Habit _habit({
  required String id,
  required String userId,
  String name = 'Koşu',
}) =>
    Habit(id: id, userId: userId, name: name, createdAt: DateTime(2026, 8, 14));

void main() {
  late DevHabitRepository repository;

  setUp(() => repository = DevHabitRepository());

  test('saveHabit başka kullanıcıya ait aynı ID kaydını değiştirmez', () async {
    await repository.saveHabit(_habit(id: 'shared', userId: 'owner'));

    await expectLater(
      repository.saveHabit(
        _habit(id: 'shared', userId: 'attacker', name: 'Değiştirildi'),
      ),
      throwsStateError,
    );

    final ownerHabits = await repository.watchHabits('owner').first;
    expect(ownerHabits, hasLength(1));
    expect(ownerHabits.single.name, 'Koşu');
    expect(await repository.watchHabits('attacker').first, isEmpty);
  });

  test('saveHabit sahibinin mevcut kaydını günceller', () async {
    await repository.saveHabit(_habit(id: 'habit', userId: 'owner'));

    await repository.saveHabit(
      _habit(id: 'habit', userId: 'owner', name: 'Bisiklet'),
    );

    final habits = await repository.watchHabits('owner').first;
    expect(habits, hasLength(1));
    expect(habits.single.name, 'Bisiklet');
  });

  test('deleteHabit başka kullanıcıya ait aynı ID kaydını silmez', () async {
    await repository.saveHabit(_habit(id: 'shared', userId: 'owner'));

    await expectLater(
      repository.deleteHabit(userId: 'attacker', id: 'shared'),
      throwsStateError,
    );

    expect(await repository.watchHabits('owner').first, hasLength(1));
  });

  test(
    'deleteHabit bulunmayan kayıt için üretim deposu gibi no-op olur',
    () async {
      await expectLater(
        repository.deleteHabit(userId: 'owner', id: 'missing'),
        completes,
      );
    },
  );

  test('updateCheckInNote boş geçen gün için upsert eder ve trimler', () async {
    final date = DateTime(2026, 8, 14, 22);
    await repository.saveHabit(_habit(id: 'habit', userId: 'owner'));

    await repository.updateCheckInNote(
      userId: 'owner',
      habitId: 'habit',
      date: date,
      note: '  Bugün dinlenmeyi seçtim.  ',
    );

    final checkIn = (await repository.watchCheckIns('owner').first).single;
    expect(checkIn.note, 'Bugün dinlenmeyi seçtim.');
    expect(checkIn.isCompleted, isFalse);
    expect(checkIn.date, DateTime(2026, 8, 14));
  });

  test('boş note tamamlanmamış yansıma belgesini kaldırır', () async {
    final date = DateTime(2026, 8, 14);
    await repository.saveHabit(_habit(id: 'habit', userId: 'owner'));
    await repository.updateCheckInNote(
      userId: 'owner',
      habitId: 'habit',
      date: date,
      note: 'Bir not',
    );

    await repository.updateCheckInNote(
      userId: 'owner',
      habitId: 'habit',
      date: date,
      note: '   ',
    );

    expect(await repository.watchCheckIns('owner').first, isEmpty);
  });

  test('tamamlanan günün notu silinince check-in korunur', () async {
    final date = DateTime(2026, 8, 14);
    await repository.saveHabit(_habit(id: 'habit', userId: 'owner'));
    await repository.toggleCheckIn(
      userId: 'owner',
      habitId: 'habit',
      date: date,
    );
    await repository.updateCheckInNote(
      userId: 'owner',
      habitId: 'habit',
      date: date,
      note: 'Not',
    );

    await repository.updateCheckInNote(
      userId: 'owner',
      habitId: 'habit',
      date: date,
      note: '',
    );

    final checkIn = (await repository.watchCheckIns('owner').first).single;
    expect(checkIn.isCompleted, isTrue);
    expect(checkIn.note, isEmpty);
  });

  test(
    'toggleCheckIn başka kullanıcıya ait habit üzerinde işlem yapmaz',
    () async {
      await repository.saveHabit(_habit(id: 'shared', userId: 'owner'));

      await expectLater(
        repository.toggleCheckIn(
          userId: 'attacker',
          habitId: 'shared',
          date: DateTime(2026, 8, 14),
        ),
        throwsStateError,
      );

      expect(await repository.watchCheckIns('owner').first, isEmpty);
      expect(await repository.watchCheckIns('attacker').first, isEmpty);
    },
  );

  test('toggleCheckIn bulunmayan habit için check-in oluşturmaz', () async {
    await expectLater(
      repository.toggleCheckIn(
        userId: 'owner',
        habitId: 'missing',
        date: DateTime(2026, 8, 14),
      ),
      throwsStateError,
    );

    expect(await repository.watchCheckIns('owner').first, isEmpty);
  });

  test(
    'toggleCheckIn canonical ID ile ekler ve ikinci çağrıda kaldırır',
    () async {
      final date = DateTime(2026, 8, 14, 22, 30);
      await repository.saveHabit(_habit(id: 'habit', userId: 'owner'));

      await repository.toggleCheckIn(
        userId: 'owner',
        habitId: 'habit',
        date: date,
      );

      final checkIns = await repository.watchCheckIns('owner').first;
      expect(checkIns, hasLength(1));
      expect(
        checkIns.single.id,
        checkInDocumentId(userId: 'owner', habitId: 'habit', date: date),
      );
      expect(checkIns.single.date, DateTime(2026, 8, 14));

      await repository.toggleCheckIn(
        userId: 'owner',
        habitId: 'habit',
        date: date,
      );
      expect(await repository.watchCheckIns('owner').first, isEmpty);
    },
  );

  test(
    'toggleCheckIn silinmiş habitin sahibine ait yetim check-inini kaldırır',
    () async {
      final date = DateTime(2026, 8, 14);
      await repository.saveHabit(_habit(id: 'habit', userId: 'owner'));
      await repository.toggleCheckIn(
        userId: 'owner',
        habitId: 'habit',
        date: date,
      );
      await repository.deleteHabit(userId: 'owner', id: 'habit');

      await repository.toggleCheckIn(
        userId: 'owner',
        habitId: 'habit',
        date: date,
      );

      expect(await repository.watchCheckIns('owner').first, isEmpty);
    },
  );
}
