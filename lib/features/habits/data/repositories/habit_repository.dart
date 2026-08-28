import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/utils/date_utils.dart';
import '../../domain/habit_validators.dart';
import '../models/check_in.dart';
import '../models/habit.dart';

abstract interface class HabitGateway {
  Stream<List<Habit>> watchHabits(String userId);
  Stream<List<CheckIn>> watchCheckIns(String userId);
  Future<void> saveHabit(Habit habit);
  Future<void> deleteHabit({required String userId, required String id});
  Future<void> toggleCheckIn({
    required String userId,
    required String habitId,
    required DateTime date,
  });
  Future<void> updateCheckInNote({
    required String userId,
    required String habitId,
    required DateTime date,
    required String note,
  });
}

class FirestoreHabitRepository implements HabitGateway {
  FirestoreHabitRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  @override
  Stream<List<Habit>> watchHabits(String userId) => _db
      .collection('habits')
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.docs
                .map((doc) => Habit.fromMap(doc.id, doc.data()))
                .toList()
              ..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
      );

  @override
  Stream<List<CheckIn>> watchCheckIns(String userId) => _db
      .collection('checkIns')
      .where('userId', isEqualTo: userId)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => CheckIn.fromMap(doc.id, doc.data()))
            .toList(),
      );

  @override
  Future<void> saveHabit(Habit habit) async {
    final ref = _db.collection('habits').doc(habit.id);
    await _db.runTransaction((transaction) async {
      final current = await transaction.get(ref);
      if (current.exists && current.data()?['userId'] != habit.userId) {
        throw StateError('Habit başka bir kullanıcıya ait.');
      }
      transaction.set(ref, habit.toMap());
    });
  }

  @override
  Future<void> deleteHabit({required String userId, required String id}) async {
    final ref = _db.collection('habits').doc(id);
    await _db.runTransaction((transaction) async {
      final current = await transaction.get(ref);
      if (!current.exists) return;
      if (current.data()?['userId'] != userId) {
        throw StateError('Habit başka bir kullanıcıya ait.');
      }
      transaction.delete(ref);
    });
  }

  @override
  Future<void> toggleCheckIn({
    required String userId,
    required String habitId,
    required DateTime date,
  }) async {
    final id = checkInDocumentId(userId: userId, habitId: habitId, date: date);
    final habitRef = _db.collection('habits').doc(habitId);
    final ref = _db.collection('checkIns').doc(id);
    await _db.runTransaction((transaction) async {
      final habit = await transaction.get(habitRef);
      final current = await transaction.get(ref);
      if (current.exists) {
        if (current.data()?['userId'] != userId ||
            current.data()?['habitId'] != habitId) {
          throw StateError('Check-in başka bir kullanıcıya veya habite ait.');
        }
        final currentNote = (current.data()?['note'] as String? ?? '').trim();
        if (current.data()?['completedAt'] != null) {
          if (currentNote.isEmpty) {
            transaction.delete(ref);
          } else {
            transaction.update(ref, {'completedAt': null});
          }
        } else {
          transaction.update(ref, {'completedAt': Timestamp.now()});
        }
      } else {
        if (!habit.exists || habit.data()?['userId'] != userId) {
          throw StateError('Habit kullanıcıya ait değil.');
        }
        transaction.set(
          ref,
          CheckIn(
            id: id,
            habitId: habitId,
            userId: userId,
            date: startOfDay(date),
            completedAt: DateTime.now(),
          ).toMap(),
        );
      }
    });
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
    final id = checkInDocumentId(userId: userId, habitId: habitId, date: date);
    final habitRef = _db.collection('habits').doc(habitId);
    final ref = _db.collection('checkIns').doc(id);
    await _db.runTransaction((transaction) async {
      final habit = await transaction.get(habitRef);
      final current = await transaction.get(ref);
      if (!habit.exists || habit.data()?['userId'] != userId) {
        throw StateError('Habit kullanıcıya ait değil.');
      }
      if (current.exists &&
          (current.data()?['userId'] != userId ||
              current.data()?['habitId'] != habitId)) {
        throw StateError('Check-in başka bir kullanıcıya veya habite ait.');
      }
      if (normalizedNote.isEmpty) {
        if (!current.exists) return;
        if (current.data()?['completedAt'] == null) {
          transaction.delete(ref);
        } else {
          transaction.update(ref, {'note': ''});
        }
        return;
      }
      if (current.exists) {
        transaction.update(ref, {'note': normalizedNote});
      } else {
        transaction.set(
          ref,
          CheckIn(
            id: id,
            habitId: habitId,
            userId: userId,
            date: startOfDay(date),
            note: normalizedNote,
          ).toMap(),
        );
      }
    });
  }
}
