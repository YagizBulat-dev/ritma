/// Süre hesaplamaları, saf fonksiyonlar.
library;

/// [start] ve [end] arası süre. Negatif fark sıfıra kırpılır (geriye
/// dönük zaman dilimi / veri bozukluğu kaynaklı negatif süreyi üretmez).
Duration durationBetween(DateTime start, DateTime end) {
  final diff = end.difference(start);
  return diff.isNegative ? Duration.zero : diff;
}
