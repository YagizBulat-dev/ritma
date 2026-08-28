import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../data/models/check_in.dart';
import '../../data/models/habit.dart';
import '../../data/repositories/habit_repository.dart';
import '../../domain/habit_validators.dart';
import 'habits_state.dart';

class HabitsCubit extends Cubit<HabitsState> {
  HabitsCubit(this._production, this._development) : super(const HabitsState());
  final HabitGateway _production;
  final HabitGateway _development;
  HabitGateway? _active;
  String? _userId;
  bool _developmentMode = false;
  StreamSubscription<List<Habit>>? _habitsSub;
  StreamSubscription<List<CheckIn>>? _checkInsSub;
  String? _streamFailureMessage;
  Future<void> watch({
    required String userId,
    required bool development,
  }) async {
    await reset();
    _userId = userId;
    _developmentMode = development;
    _active = development ? _development : _production;
    _streamFailureMessage = null;
    emit(const HabitsState(status: HabitsStatus.loading));
    _habitsSub = _active!
        .watchHabits(userId)
        .listen(
          (items) => _emitStreamData(habits: items),
          onError: (_) => _emitStreamFailure('Alışkanlıklar yüklenemedi.'),
        );
    _checkInsSub = _active!
        .watchCheckIns(userId)
        .listen(
          (items) => _emitStreamData(checkIns: items),
          onError: (_) => _emitStreamFailure('İşaretlemeler yüklenemedi.'),
        );
  }

  void _emitStreamData({List<Habit>? habits, List<CheckIn>? checkIns}) {
    emit(
      state.copyWith(
        status: _streamFailureMessage == null
            ? HabitsStatus.success
            : HabitsStatus.failure,
        habits: habits,
        checkIns: checkIns,
        message: _streamFailureMessage,
      ),
    );
  }

  void _emitStreamFailure(String message) {
    _streamFailureMessage ??= message;
    emit(
      state.copyWith(
        status: HabitsStatus.failure,
        message: _streamFailureMessage,
      ),
    );
  }

  Future<void> retry() async {
    final userId = _userId;
    if (userId == null) return;
    await watch(userId: userId, development: _developmentMode);
  }

  Future<void> save({
    String? id,
    required String name,
    required String description,
    required HabitFrequency frequency,
    required List<int> weekdays,
    DateTime? createdAt,
  }) async {
    try {
      final active = _requireActive();
      final normalizedName = HabitValidators.normalizeHabitName(name);
      final normalizedWeekdays = weekdays.toSet().toList()..sort();
      final validationMessage = validateHabit(
        id: id,
        name: normalizedName,
        frequency: frequency,
        weekdays: normalizedWeekdays,
        existingHabits: state.habits,
      );
      if (validationMessage != null) throw ArgumentError(validationMessage);
      await active.saveHabit(
        Habit(
          id: id ?? const Uuid().v4(),
          userId: _requireUserId(),
          name: normalizedName,
          description: description.trim(),
          weekdays: normalizedWeekdays,
          frequency: frequency,
          createdAt: createdAt ?? DateTime.now(),
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: HabitsStatus.failure,
          message: 'Alışkanlık kaydedilemedi.',
        ),
      );
      rethrow;
    }
  }

  /// Form dışından gelen kayıt istekleri için de aynı nazik kuralları uygular.
  static String? validateHabit({
    String? id,
    required String name,
    required HabitFrequency frequency,
    required List<int> weekdays,
    required List<Habit> existingHabits,
  }) {
    name = HabitValidators.normalizeHabitName(name);
    final nameMessage = HabitValidators.validateHabitName(name);
    if (nameMessage != null) return nameMessage;
    if (existingHabits.any(
      (habit) =>
          habit.id != id &&
          HabitValidators.normalizedNameForComparison(habit.name) ==
              HabitValidators.normalizedNameForComparison(name),
    )) {
      return 'Bu isimde bir alışkanlık zaten var. İstersen adını biraz değiştirebilirsin.';
    }
    final uniqueDays = weekdays.toSet();
    if (uniqueDays.length != weekdays.length ||
        uniqueDays.any((day) => day < 1 || day > 7)) {
      return 'Günleri yeniden gözden geçirebilirsin.';
    }
    final isScheduleValid = switch (frequency) {
      HabitFrequency.daily => uniqueDays.length == 7,
      HabitFrequency.weekdays =>
        uniqueDays.length == 5 &&
            uniqueDays.every((day) => day >= 1 && day <= 5),
      HabitFrequency.custom => uniqueDays.isNotEmpty,
    };
    return isScheduleValid
        ? null
        : 'Bu sıklık için uygun günleri seçebilirsin.';
  }

  Future<void> archive(Habit habit, {required bool archived}) async {
    try {
      await _requireActive().saveHabit(habit.copyWith(archived: archived));
    } catch (_) {
      emit(
        state.copyWith(
          status: HabitsStatus.failure,
          message: 'Alışkanlık güncellenemedi.',
        ),
      );
      rethrow;
    }
  }

  Future<void> delete(String id) async {
    try {
      await _requireActive().deleteHabit(userId: _requireUserId(), id: id);
    } catch (_) {
      emit(
        state.copyWith(
          status: HabitsStatus.failure,
          message: 'Alışkanlık silinemedi.',
        ),
      );
      rethrow;
    }
  }

  Future<void> toggle(String habitId, DateTime date) async {
    try {
      await _requireActive().toggleCheckIn(
        userId: _requireUserId(),
        habitId: habitId,
        date: date,
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: HabitsStatus.failure,
          message: 'İşaretleme kaydedilemedi.',
        ),
      );
      rethrow;
    }
  }

  Future<void> saveNote({
    required String habitId,
    required DateTime date,
    required String note,
  }) async {
    final normalizedNote = HabitValidators.normalizeNote(note);
    final validationMessage = HabitValidators.validateNote(normalizedNote);
    if (validationMessage != null) throw ArgumentError(validationMessage);
    try {
      await _requireActive().updateCheckInNote(
        userId: _requireUserId(),
        habitId: habitId,
        date: date,
        note: normalizedNote,
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: HabitsStatus.failure,
          message: 'Günün notu kaydedilemedi.',
        ),
      );
      rethrow;
    }
  }

  HabitGateway _requireActive() =>
      _active ?? (throw StateError('Habit deposu hazır değil.'));
  String _requireUserId() =>
      _userId ?? (throw StateError('Kullanıcı oturumu hazır değil.'));
  Future<void> reset() async {
    await _habitsSub?.cancel();
    await _checkInsSub?.cancel();
    _habitsSub = null;
    _checkInsSub = null;
    _active = null;
    _userId = null;
    _developmentMode = false;
    _streamFailureMessage = null;
    emit(const HabitsState());
  }

  @override
  Future<void> close() async {
    await _habitsSub?.cancel();
    await _checkInsSub?.cancel();
    return super.close();
  }
}
