/// Outdoor aktivite türleri. Ritma MVP aktivite seti: koşu, yürüyüş, bisiklet.
enum ActivityType { run, walk, bike }

/// [ActivityType] için serileştirme / MET / görünüm yardımcıları.
extension ActivityTypeX on ActivityType {
  /// Firestore'da saklanan kararlı anahtar (küçük harf, enum adıyla aynı).
  String get key => name;

  /// Kullanıcıya gösterilebilir Türkçe etiket.
  String get label => switch (this) {
    ActivityType.run => 'Koşu',
    ActivityType.walk => 'Yürüyüş',
    ActivityType.bike => 'Bisiklet',
  };

  /// Compendium of Physical Activities (Ainsworth ve ark.) MET değeri —
  /// kalori tahmininin varsayılan temeli:
  /// - run:  9.8 MET (≈9.6 km/s tempo)
  /// - walk: 3.5 MET (orta tempo)
  /// - bike: 7.5 MET (16-19 km/s)
  double get metValue => switch (this) {
    ActivityType.run => 9.8,
    ActivityType.walk => 3.5,
    ActivityType.bike => 7.5,
  };

  /// Bilinmeyen / boş anahtarı varsayılan olarak [ActivityType.run]'a çözer.
  static ActivityType fromKey(String? key) {
    return ActivityType.values.firstWhere(
      (type) => type.key == key,
      orElse: () => ActivityType.run,
    );
  }
}
