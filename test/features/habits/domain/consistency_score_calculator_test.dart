import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/core/utils/date_utils.dart';
import 'package:ritma/features/habits/data/models/check_in.dart';
import 'package:ritma/features/habits/data/models/habit.dart';
import 'package:ritma/features/habits/data/repositories/dev_habit_repository.dart';
import 'package:ritma/features/habits/domain/consistency_score_calculator.dart';

void main() {
  final referenceDate = DateTime(2026, 8, 14, 18);

  CheckIn checkIn(DateTime date, [String? id]) => CheckIn(
    id: id ?? checkInDocumentId(userId: 'user', habitId: 'habit', date: date),
    habitId: 'habit',
    userId: 'user',
    date: date,
    completedAt: date,
  );

  List<CheckIn> completedRange(int startDaysAgo, int endDaysAgo) => [
    for (var daysAgo = startDaysAgo; daysAgo >= endDaysAgo; daysAgo--)
      checkIn(referenceDate.subtract(Duration(days: daysAgo)), '$daysAgo'),
  ];

  test('30 günün tamamı tamamlandıysa 1.0 döndürür', () {
    expect(calculateConsistencyScore(completedRange(29, 0), referenceDate), 1);
  });

  test('hiç kayıt yoksa günleri nötr kabul eder', () {
    expect(calculateConsistencyScore(const [], referenceDate), 0.5);
  });

  test('tek kaçırılan gün yalnızca küçük bir düşüş yaratır', () {
    final checks = completedRange(29, 0)..removeAt(10);
    expect(
      calculateConsistencyScore(checks, referenceDate),
      closeTo(0.9913, 0.0001),
    );
  });

  test(
    'son hafta kötü olduğunda önceki iyi döneme rağmen yakın dönem ağır basar',
    () {
      expect(
        calculateConsistencyScore(completedRange(29, 7), referenceDate),
        closeTo(0.7, 0.0001),
      );
    },
  );

  test('30 günlük pencerenin dışındaki kayıtları yok sayar', () {
    final outside = checkIn(referenceDate.subtract(const Duration(days: 30)));
    final future = checkIn(
      referenceDate.add(const Duration(days: 1)),
      'future',
    );
    expect(calculateConsistencyScore([outside, future], referenceDate), 0.5);
  });

  test('7/23 sınırlarında doğru ağırlığı uygular', () {
    final day7 = checkIn(referenceDate.subtract(const Duration(days: 6)));
    final day8 = checkIn(
      referenceDate.subtract(const Duration(days: 7)),
      'day8',
    );

    expect(
      calculateConsistencyScore([day7], referenceDate),
      closeTo(0.5 + 0.6 / 14, 0.0001),
    );
    expect(
      calculateConsistencyScore([day8], referenceDate),
      closeTo(0.5 + 0.4 / 46, 0.0001),
    );
  });

  test('aynı güne ait mükerrer kayıtları bir kez sayar', () {
    final date = referenceDate.subtract(const Duration(days: 2));
    expect(
      calculateConsistencyScore([
        checkIn(date),
        checkIn(date, 'duplicate'),
      ], referenceDate),
      closeTo(0.5 + 0.6 / 14, 0.0001),
    );
  });

  test('saat dilimi ve saat bilgisi gün anahtarını değiştirmez', () {
    expect(dateKey(DateTime(2026, 8, 14, 23, 59)), '2026-08-14');
    expect(dateKey(DateTime.utc(2026, 8, 14, 0, 1)), '2026-08-14');
    expect(startOfDay(DateTime(2026, 8, 14, 18, 20)), DateTime(2026, 8, 14));
  });

  test('Habit serileştirmesi alanları ve varsayılanları korur', () {
    final habit = Habit(
      id: 'habit-1',
      userId: 'user-1',
      name: 'Su iç',
      description: 'Bir bardak',
      frequency: HabitFrequency.custom,
      weekdays: const [1, 3, 5],
      createdAt: DateTime(2026, 8, 14, 9),
      archived: true,
    );

    final restored = Habit.fromMap(habit.id, habit.toMap());
    expect(restored, habit);
    expect(
      Habit.fromMap('legacy', {
        'userId': 'user',
        'name': 'Eski kayıt',
        'createdAt': Timestamp.fromDate(referenceDate),
      }).weekdays,
      const [1, 2, 3, 4, 5, 6, 7],
    );
  });

  test('bozuk alışkanlık verisini sessizce varsayılanlarla onarmaz', () {
    expect(
      () => Habit.fromMap('habit', {
        'userId': 'user',
        'name': 'Oku',
        'createdAt': 'tarih değil',
      }),
      throwsFormatException,
    );
  });

  test('60 karakterden uzun boş olmayan legacy alışkanlık adını okur', () {
    final legacyName = 'a' * 61;

    final habit = Habit.fromMap('legacy-long-name', {
      'userId': 'user',
      'name': legacyName,
      'createdAt': Timestamp.fromDate(referenceDate),
    });

    expect(habit.name, legacyName);
  });

  test('CheckIn serileştirmesi gün ve tamamlanma anını korur', () {
    final check = checkIn(DateTime(2026, 8, 14, 16, 30));
    final restored = CheckIn.fromMap(check.id, check.toMap());
    expect(restored.id, check.id);
    expect(restored.habitId, check.habitId);
    expect(restored.userId, check.userId);
    expect(restored.date, DateTime(2026, 8, 14));
    expect(restored.completedAt, check.completedAt);
  });

  test(
    'geliştirme deposu kullanıcıya ait ilk veriyi yayınlar ve gün anahtarıyla toggle eder',
    () async {
      final repository = DevHabitRepository();
      final habits = <List<Habit>>[];
      final checkIns = <List<CheckIn>>[];
      final habitsSub = repository.watchHabits('user').listen(habits.add);
      final checkInsSub = repository.watchCheckIns('user').listen(checkIns.add);
      await Future<void>.delayed(Duration.zero);

      final habit = Habit(
        id: 'habit',
        userId: 'user',
        name: 'Oku',
        createdAt: referenceDate,
      );
      final otherHabit = Habit(
        id: 'other',
        userId: 'other-user',
        name: 'Diğer',
        createdAt: referenceDate,
      );
      await repository.saveHabit(habit);
      await repository.saveHabit(otherHabit);
      await repository.toggleCheckIn(
        userId: 'user',
        habitId: habit.id,
        date: referenceDate,
      );
      await repository.toggleCheckIn(
        userId: 'other-user',
        habitId: otherHabit.id,
        date: referenceDate,
      );
      await repository.toggleCheckIn(
        userId: 'user',
        habitId: habit.id,
        date: DateTime(2026, 8, 14, 22),
      );
      await Future<void>.delayed(Duration.zero);

      expect(habits.last, [habit]);
      expect(checkIns.last, isEmpty);
      await habitsSub.cancel();
      await checkInsSub.cancel();
    },
  );

  test(
    'geliştirme deposu farklı kullanıcı habitlerinin check-inlerini ayırır',
    () async {
      final repository = DevHabitRepository();
      final firstUser = <List<CheckIn>>[];
      final secondUser = <List<CheckIn>>[];
      final firstSub = repository.watchCheckIns('user-1').listen(firstUser.add);
      final secondSub = repository
          .watchCheckIns('user-2')
          .listen(secondUser.add);
      await Future<void>.delayed(Duration.zero);

      await repository.saveHabit(
        Habit(
          id: 'habit-1',
          userId: 'user-1',
          name: 'Birinci',
          createdAt: referenceDate,
        ),
      );
      await repository.saveHabit(
        Habit(
          id: 'habit-2',
          userId: 'user-2',
          name: 'İkinci',
          createdAt: referenceDate,
        ),
      );

      await repository.toggleCheckIn(
        userId: 'user-1',
        habitId: 'habit-1',
        date: referenceDate,
      );
      await repository.toggleCheckIn(
        userId: 'user-2',
        habitId: 'habit-2',
        date: referenceDate,
      );
      await Future<void>.delayed(Duration.zero);

      expect(firstUser.last.single.userId, 'user-1');
      expect(secondUser.last.single.userId, 'user-2');

      await repository.toggleCheckIn(
        userId: 'user-1',
        habitId: 'habit-1',
        date: DateTime(2026, 8, 14, 23),
      );
      await Future<void>.delayed(Duration.zero);

      expect(firstUser.last, isEmpty);
      expect(secondUser.last.single.userId, 'user-2');
      await firstSub.cancel();
      await secondSub.cancel();
    },
  );

  test('geliştirme deposu habit silerken check-in geçmişini korur', () async {
    final repository = DevHabitRepository();
    final checkIns = <List<CheckIn>>[];
    final sub = repository.watchCheckIns('user').listen(checkIns.add);
    await Future<void>.delayed(Duration.zero);

    await repository.saveHabit(
      Habit(id: 'habit', userId: 'user', name: 'Oku', createdAt: referenceDate),
    );
    await repository.toggleCheckIn(
      userId: 'user',
      habitId: 'habit',
      date: referenceDate,
    );
    await repository.deleteHabit(userId: 'user', id: 'habit');
    await Future<void>.delayed(Duration.zero);

    expect(checkIns.last.single.habitId, 'habit');
    await sub.cancel();
  });
}
