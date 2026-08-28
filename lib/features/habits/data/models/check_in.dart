import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/utils/date_utils.dart';
import '../../domain/habit_validators.dart';

class CheckIn extends Equatable {
  const CheckIn({
    required this.id,
    required this.habitId,
    required this.userId,
    required this.date,
    this.completedAt,
    this.note = '',
  });

  final String id;
  final String habitId;
  final String userId;
  final DateTime date;

  /// `null`, yalnızca not taşıyan ve tamamlanmamış bir gün kaydıdır.
  final DateTime? completedAt;
  final String note;

  bool get isCompleted => completedAt != null;

  Map<String, Object?> toMap() {
    final normalizedNote = HabitValidators.normalizeNote(note);
    final noteError = HabitValidators.validateNote(normalizedNote);
    if (noteError != null) throw FormatException(noteError);
    return {
      'habitId': habitId,
      'userId': userId,
      'date': Timestamp.fromDate(canonicalDayTimestamp(date)),
      'completedAt': completedAt == null
          ? null
          : Timestamp.fromDate(completedAt!),
      'note': normalizedNote,
    };
  }

  factory CheckIn.fromMap(String id, Map<String, Object?> map) {
    if (map['habitId'] is! String ||
        map['userId'] is! String ||
        !_isDate(map['date']) ||
        (map['completedAt'] != null && !_isDate(map['completedAt'])) ||
        (map.containsKey('note') && map['note'] is! String)) {
      throw FormatException('Geçersiz check-in verisi: $id');
    }

    final habitId = map['habitId'] as String;
    final userId = map['userId'] as String;
    final rawDate = _dateFrom(map['date']);
    if (id.trim().isEmpty ||
        id != id.trim() ||
        habitId.trim().isEmpty ||
        habitId != habitId.trim() ||
        userId.trim().isEmpty ||
        userId != userId.trim() ||
        !_isCanonicalDay(rawDate)) {
      throw FormatException('Canonical olmayan check-in tarihi: $id');
    }

    if (id !=
        checkInDocumentId(userId: userId, habitId: habitId, date: rawDate)) {
      throw FormatException('Check-in kimliği alanlarla eşleşmiyor: $id');
    }

    // `note` yalnızca bu alan eklenmeden önce yazılmış legacy belgelerde
    // eksik olabilir. Yeni canonical belgeler, boş not için dahi bu alanı
    // `''` olarak yazar; bu nedenle mevcut boş/default davranışı korunur.
    final note = HabitValidators.normalizeNote(map['note'] as String? ?? '');
    if (HabitValidators.validateNote(note) != null) {
      throw FormatException('Geçersiz check-in notu: $id');
    }
    return CheckIn(
      id: id,
      habitId: habitId,
      userId: userId,
      date: startOfDay(rawDate.toUtc()),
      completedAt: map['completedAt'] == null
          ? null
          : _dateFrom(map['completedAt']),
      note: note,
    );
  }

  @override
  List<Object?> get props => [id, habitId, userId, date, completedAt, note];
}

bool _isDate(Object? value) => value is Timestamp || value is DateTime;

DateTime _dateFrom(Object? value) => switch (value) {
  Timestamp timestamp => timestamp.toDate(),
  DateTime date => date,
  _ => throw FormatException('Tarih okunamadı.'),
};

bool _isCanonicalDay(DateTime value) =>
    value.toUtc().hour == 0 &&
    value.toUtc().minute == 0 &&
    value.toUtc().second == 0 &&
    value.toUtc().millisecond == 0 &&
    value.toUtc().microsecond == 0;
