import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/features/habits/data/models/check_in.dart';
import 'package:ritma/features/habits/presentation/widgets/habit_heatmap.dart';

void main() {
  test('toMap date alanını canonical UTC gün başlangıcı olarak yazar', () {
    final checkIn = CheckIn(
      id: 'user_habit_2026-08-14',
      habitId: 'habit',
      userId: 'user',
      date: DateTime(2026, 8, 14, 23, 45),
      completedAt: DateTime(2026, 8, 14, 23, 46),
    );

    final date = checkIn.toMap()['date']! as Timestamp;

    expect(
      date.millisecondsSinceEpoch,
      DateTime.utc(2026, 8, 14).millisecondsSinceEpoch,
    );
  });

  test('bozuk zorunlu alanları kontrollü biçimde reddeder', () {
    expect(
      () => CheckIn.fromMap('check', const {'habitId': 'habit'}),
      throwsFormatException,
    );
  });

  test(
    'canonical kimlik ve kritik string alanlarının ham değerlerini doğrular',
    () {
      final date = Timestamp.fromDate(DateTime.utc(2026, 8, 14));

      for (final invalid in [
        (id: ' user_habit_2026-08-14', habitId: 'habit', userId: 'user'),
        (id: 'user_habit_2026-08-14', habitId: ' habit ', userId: 'user'),
        (id: 'user_habit_2026-08-14', habitId: 'habit', userId: ' user '),
        (id: 'another-id', habitId: 'habit', userId: 'user'),
      ]) {
        expect(
          () => CheckIn.fromMap(invalid.id, {
            'habitId': invalid.habitId,
            'userId': invalid.userId,
            'date': date,
            'completedAt': null,
            'note': '',
          }),
          throwsFormatException,
        );
      }
    },
  );

  test('canonical olmayan date alanını sessizce normalize etmez', () {
    expect(
      () => CheckIn.fromMap('user_habit_2026-08-14', {
        'habitId': 'habit',
        'userId': 'user',
        'date': Timestamp.fromDate(DateTime.utc(2026, 8, 14, 12)),
        'completedAt': Timestamp.fromDate(DateTime.utc(2026, 8, 14, 12)),
        'note': '',
      }),
      throwsFormatException,
    );
  });

  test('canonical date için sıfırdan farklı mikrosaniyeyi reddeder', () {
    expect(
      () => CheckIn.fromMap('user_habit_2026-08-14', {
        'habitId': 'habit',
        'userId': 'user',
        'date': Timestamp.fromMicrosecondsSinceEpoch(
          DateTime.utc(2026, 8, 14).microsecondsSinceEpoch + 1,
        ),
        'completedAt': null,
        'note': 'Not',
      }),
      throwsFormatException,
    );
  });

  test('notu trim eder, 280 üzerini reddeder ve null completedAt okur', () {
    final checkIn = CheckIn.fromMap('user_habit_2026-08-14', {
      'habitId': 'habit',
      'userId': 'user',
      'date': Timestamp.fromDate(DateTime.utc(2026, 8, 14)),
      'completedAt': null,
      'note': '  Bugün dinlendim.  ',
    });

    expect(checkIn.note, 'Bugün dinlendim.');
    expect(checkIn.isCompleted, isFalse);
    expect(
      () => CheckIn.fromMap('user_habit_2026-08-14', {
        'habitId': 'habit',
        'userId': 'user',
        'date': Timestamp.fromDate(DateTime.utc(2026, 8, 14)),
        'completedAt': null,
        'note': 'a' * 281,
      }),
      throwsFormatException,
    );
  });

  test('yalnızca not içeren kaydı ve notsuz legacy kaydı korur', () {
    final noteOnly = CheckIn.fromMap('user_habit_2026-08-14', {
      'habitId': 'habit',
      'userId': 'user',
      'date': Timestamp.fromDate(DateTime.utc(2026, 8, 14)),
      'completedAt': null,
      'note': 'Dinlenme günü',
    });
    final legacy = CheckIn.fromMap('user_habit_2026-08-15', {
      'habitId': 'habit',
      'userId': 'user',
      'date': Timestamp.fromDate(DateTime.utc(2026, 8, 15)),
      'completedAt': null,
    });

    expect(noteOnly.note, 'Dinlenme günü');
    expect(noteOnly.isCompleted, isFalse);
    expect(legacy.note, isEmpty);
    expect(legacy.isCompleted, isFalse);
  });

  testWidgets('ısı haritası tamamlanan günün erişilebilir durumunu açıklar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HabitHeatmap(
            completedDates: [DateTime(2026, 8, 14)],
            days: 1,
            referenceDate: DateTime(2026, 8, 14),
          ),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('2026-08-14, tamamlandı')),
      matchesSemantics(
        label: '2026-08-14, tamamlandı',
        hasCheckedState: true,
        isChecked: true,
      ),
    );
  });
}
