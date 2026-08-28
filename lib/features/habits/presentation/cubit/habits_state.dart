import 'package:equatable/equatable.dart';

import '../../data/models/check_in.dart';
import '../../data/models/habit.dart';

enum HabitsStatus { initial, loading, success, failure }

class HabitsState extends Equatable {
  const HabitsState({
    this.status = HabitsStatus.initial,
    this.habits = const [],
    this.checkIns = const [],
    this.message,
  });
  final HabitsStatus status;
  final List<Habit> habits;
  final List<CheckIn> checkIns;
  final String? message;
  HabitsState copyWith({
    HabitsStatus? status,
    List<Habit>? habits,
    List<CheckIn>? checkIns,
    String? message,
  }) => HabitsState(
    status: status ?? this.status,
    habits: habits ?? this.habits,
    checkIns: checkIns ?? this.checkIns,
    message: message,
  );
  bool isDone(String habitId, DateTime date) => checkIns.any(
    (item) =>
        item.habitId == habitId &&
        item.isCompleted &&
        item.date.year == date.year &&
        item.date.month == date.month &&
        item.date.day == date.day,
  );
  CheckIn? checkInFor(String habitId, DateTime date) {
    for (final item in checkIns) {
      if (item.habitId == habitId &&
          item.date.year == date.year &&
          item.date.month == date.month &&
          item.date.day == date.day) {
        return item;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => [status, habits, checkIns, message];
}
