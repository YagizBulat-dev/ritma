/// Alışkanlık girdilerinin istemci tarafındaki tek doğrulama kaynağı.
///
/// Aynı sayısal sınırlar `firestore.rules` içinde de açıkça tekrarlanır;
/// Firestore rules Dart kodu import edemediği için iki dosya birlikte
/// güncellenmelidir.
abstract final class HabitValidators {
  static const int habitNameMaxLength = 60;
  static const int checkInNoteMaxLength = 280;

  static String normalizeHabitName(String value) => value.trim();

  static String normalizeNote(String value) => value.trim();

  static String? validateHabitName(String? value) {
    final normalized = normalizeHabitName(value ?? '');
    if (normalized.isEmpty) return 'Bir ad seçmen yeterli.';
    if (normalized.runes.length > habitNameMaxLength) {
      return 'Adı biraz kısaltmayı deneyebilirsin '
          '(en fazla $habitNameMaxLength karakter).';
    }
    return null;
  }

  static String? validateNote(String? value) {
    final normalized = normalizeNote(value ?? '');
    if (normalized.runes.length > checkInNoteMaxLength) {
      return 'Notunu biraz kısaltmayı deneyebilirsin '
          '(en fazla $checkInNoteMaxLength karakter).';
    }
    return null;
  }

  static String normalizedNameForComparison(String value) => normalizeHabitName(
    value,
  ).replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
}
