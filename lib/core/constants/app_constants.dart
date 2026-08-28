abstract final class AppConstants {
  static const String appName = 'ritma';

  /// Türkçe gün adları (Pazartesi indeksi 0 olacak şekilde; DateTime.weekday
  /// 1=Pzt..7=Paz olduğu için liste [index] = weekday-1 kullanılır).
  static const List<String> dayLabelsShort = [
    'Pzt',
    'Sal',
    'Çar',
    'Per',
    'Cum',
    'Cmt',
    'Paz',
  ];
  static const List<String> dayLabelsFull = [
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];
  static const List<String> monthLabels = [
    'Oca',
    'Şub',
    'Mar',
    'Nis',
    'May',
    'Haz',
    'Tem',
    'Ağu',
    'Eyl',
    'Eki',
    'Kas',
    'Ara',
  ];
}
