import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../../domain/habit_validators.dart';

enum HabitFrequency { daily, weekdays, custom }

class Habit extends Equatable {
  const Habit({
    required this.id,
    required this.userId,
    required this.name,
    required this.createdAt,
    this.description = '',
    this.frequency = HabitFrequency.daily,
    this.weekdays = const [1, 2, 3, 4, 5, 6, 7],
    this.archived = false,
  });

  final String id;
  final String userId;
  final String name;
  final String description;
  final HabitFrequency frequency;
  final List<int> weekdays;
  final DateTime createdAt;
  final bool archived;

  bool isScheduledOn(DateTime date) => weekdays.contains(date.weekday);

  Habit copyWith({
    String? name,
    String? description,
    HabitFrequency? frequency,
    List<int>? weekdays,
    bool? archived,
  }) => Habit(
    id: id,
    userId: userId,
    name: name ?? this.name,
    description: description ?? this.description,
    frequency: frequency ?? this.frequency,
    weekdays: weekdays ?? this.weekdays,
    createdAt: createdAt,
    archived: archived ?? this.archived,
  );

  Map<String, Object?> toMap() {
    final normalizedName = HabitValidators.normalizeHabitName(name);
    if (normalizedName.isEmpty) {
      throw const FormatException('Alışkanlık adı boş olamaz.');
    }
    return {
      'userId': userId,
      'name': normalizedName,
      'description': description,
      'frequency': frequency.name,
      'weekdays': weekdays,
      'createdAt': Timestamp.fromDate(createdAt),
      'archived': archived,
    };
  }

  factory Habit.fromMap(String id, Map<String, Object?> map) {
    final frequencyValue = map['frequency'];
    final frequency = frequencyValue == null
        ? HabitFrequency
              .daily // Eski kayıtlar frequency alanını içermeyebilir.
        : HabitFrequency.values
              .where((item) => item.name == frequencyValue)
              .firstOrNull;
    if (id.trim().isEmpty ||
        map['userId'] is! String ||
        (map['userId'] as String).trim().isEmpty ||
        map['name'] is! String ||
        (map['name'] as String).trim().isEmpty ||
        frequency == null ||
        !_isTimestamp(map['createdAt']) ||
        (map.containsKey('description') && map['description'] is! String) ||
        (map.containsKey('archived') && map['archived'] is! bool)) {
      throw FormatException('Geçersiz alışkanlık verisi: $id');
    }
    final weekdays = _weekdaysFrom(map['weekdays']);
    if (weekdays == null || !_hasValidSchedule(frequency, weekdays)) {
      throw FormatException('Geçersiz alışkanlık günleri: $id');
    }
    return Habit(
      id: id,
      userId: (map['userId'] as String).trim(),
      // 60 karakter sınırından önce yazılmış, boş olmayan legacy adları okumaya
      // devam ederiz. Yeni/değiştirilen adlar Form, Cubit ve rules'ta sınırlıdır.
      name: HabitValidators.normalizeHabitName(map['name'] as String),
      description: (map['description'] as String?)?.trim() ?? '',
      frequency: frequency,
      weekdays: weekdays,
      createdAt: _dateFrom(map['createdAt']),
      archived: map['archived'] as bool? ?? false,
    );
  }

  @override
  List<Object?> get props => [
    id,
    userId,
    name,
    description,
    frequency,
    weekdays,
    createdAt,
    archived,
  ];
}

bool _isTimestamp(Object? value) => value is Timestamp || value is DateTime;

DateTime _dateFrom(Object? value) => switch (value) {
  Timestamp timestamp => timestamp.toDate(),
  DateTime date => date,
  _ => throw FormatException('Tarih okunamadı.'),
};

List<int>? _weekdaysFrom(Object? value) {
  if (value == null) return const [1, 2, 3, 4, 5, 6, 7];
  if (value is! List || value.any((day) => day is! int || day < 1 || day > 7)) {
    return null;
  }
  final weekdays = value.cast<int>().toSet().toList()..sort();
  return weekdays.isEmpty || weekdays.length != value.length ? null : weekdays;
}

bool _hasValidSchedule(HabitFrequency frequency, List<int> weekdays) =>
    switch (frequency) {
      HabitFrequency.daily => weekdays.length == 7,
      HabitFrequency.weekdays =>
        weekdays.length == 5 && weekdays.every((day) => day >= 1 && day <= 5),
      HabitFrequency.custom => weekdays.isNotEmpty,
    };
