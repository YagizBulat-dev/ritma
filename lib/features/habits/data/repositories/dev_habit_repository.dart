import 'dart:async';

import '../../../../core/utils/date_utils.dart';
import '../../domain/habit_validators.dart';
import '../models/check_in.dart';
import '../models/habit.dart';
import 'habit_repository.dart';

/// Yalnızca debug oturumunda kullanılan süreç-içi depo; Firebase'e hiç bağlanmaz.
class DevHabitRepository implements HabitGateway {
  final _habits = <Habit>[];
  final _checkIns = <CheckIn>[];
  final _habitController = StreamController<List<Habit>>.broadcast();
  final _checkInController = StreamController<List<CheckIn>>.broadcast();

  @override
  Stream<List<Habit>> watchHabits(String userId) async* {
    List<Habit> forUser(List<Habit> items) =>
        List.unmodifiable(items.where((item) => item.userId == userId));
    yield forUser(_habits);
    yield* _habitController.stream.map(forUser);
  }

  @override
  Stream<List<CheckIn>> watchCheckIns(String userId) async* {
    List<CheckIn> forUser(List<CheckIn> items) =>
        List.unmodifiable(items.where((item) => item.userId == userId));
    yield forUser(_checkIns);
    yield* _checkInController.stream.map(forUser);
  }

  @override
  Future<void> saveHabit(Habit habit) async {
    final index = _habits.indexWhere((item) => item.id == habit.id);
    if (index >= 0 && _habits[index].userId != habit.userId) {
      throw StateError('Habit başka bir kullanıcıya ait.');
    }
    if (index >= 0) {
      _habits[index] = habit;
    } else {
      _habits.add(habit);
    }
    _habitController.add(List.unmodifiable(_habits));
  }

  @override
  Future<void> deleteHabit({required String userId, required String id}) async {
    final index = _habits.indexWhere((item) => item.id == id);
    if (index < 0) return;
    if (_habits[index].userId != userId) {
      throw StateError('Habit başka bir kullanıcıya ait.');
    }
    _habits.removeAt(index);
    // Firestore deposuyla aynı şekilde check-in geçmişini otomatik silmeyiz.
    // Yetim kayıtların temizliği açık bir veri saklama kararıyla yapılmalıdır.
    _habitController.add(List.unmodifiable(_habits));
  }

  @override
  Future<void> toggleCheckIn({
    required String userId,
    required String habitId,
    required DateTime date,
  }) async {
    final id = checkInDocumentId(userId: userId, habitId: habitId, date: date);
    final index = _checkIns.indexWhere((item) => item.id == id);
    if (index >= 0) {
      final current = _checkIns[index];
      if (current.userId != userId || current.habitId != habitId) {
        throw StateError('Check-in başka bir kullanıcıya veya habite ait.');
      }
      if (current.isCompleted) {
        if (current.note.isEmpty) {
          _checkIns.removeAt(index);
        } else {
          _checkIns[index] = CheckIn(
            id: current.id,
            habitId: current.habitId,
            userId: current.userId,
            date: current.date,
            note: current.note,
          );
        }
      } else {
        _checkIns[index] = CheckIn(
          id: current.id,
          habitId: current.habitId,
          userId: current.userId,
          date: current.date,
          completedAt: DateTime.now(),
          note: current.note,
        );
      }
    } else {
      final habit = _habits.where((item) => item.id == habitId).firstOrNull;
      if (habit == null || habit.userId != userId) {
        throw StateError('Habit kullanıcıya ait değil.');
      }
      _checkIns.add(
        CheckIn(
          id: id,
          habitId: habitId,
          userId: userId,
          date: startOfDay(date),
          completedAt: DateTime.now(),
        ),
      );
    }
    _checkInController.add(List.unmodifiable(_checkIns));
  }

  @override
  Future<void> updateCheckInNote({
    required String userId,
    required String habitId,
    required DateTime date,
    required String note,
  }) async {
    final normalizedNote = HabitValidators.normalizeNote(note);
    final validationMessage = HabitValidators.validateNote(normalizedNote);
    if (validationMessage != null) throw ArgumentError(validationMessage);
    final habit = _habits.where((item) => item.id == habitId).firstOrNull;
    if (habit == null || habit.userId != userId) {
      throw StateError('Habit kullanıcıya ait değil.');
    }
    final id = checkInDocumentId(userId: userId, habitId: habitId, date: date);
    final index = _checkIns.indexWhere((item) => item.id == id);
    if (index >= 0) {
      final current = _checkIns[index];
      if (current.userId != userId || current.habitId != habitId) {
        throw StateError('Check-in başka bir kullanıcıya veya habite ait.');
      }
      if (normalizedNote.isEmpty && !current.isCompleted) {
        _checkIns.removeAt(index);
      } else {
        _checkIns[index] = CheckIn(
          id: current.id,
          habitId: current.habitId,
          userId: current.userId,
          date: current.date,
          completedAt: current.completedAt,
          note: normalizedNote,
        );
      }
    } else if (normalizedNote.isNotEmpty) {
      _checkIns.add(
        CheckIn(
          id: id,
          habitId: habitId,
          userId: userId,
          date: startOfDay(date),
          note: normalizedNote,
        ),
      );
    }
    _checkInController.add(List.unmodifiable(_checkIns));
  }
}
