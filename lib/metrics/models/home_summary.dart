import 'package:equatable/equatable.dart';

import '../../activity/data/models/activity_record.dart';
import 'activity_summary.dart';

/// Ana sayfanın ihtiyaç duyduğu tüm özet verilerini tek yapıda toplar.
///
/// Saf hesaplayıcı ([HomeSummaryCalculator]) tarafından üretilir; UI bu yapıyı
/// doğrudan görselleştirir. "Negatif streak / kaçırma" kavramı yoktur —
/// bugün, hafta, ay ve toplam yalnızca olumlu (ne yapıldı) veriyi taşır.
class HomeSummary extends Equatable {
  const HomeSummary({
    required this.today,
    required this.week,
    required this.month,
    required this.total,
    required this.rhythmScore,
    required this.recent,
  });

  /// Bugünkü özet (bugün başlangıcı .. bugün sonu).
  final ActivitySummary today;

  /// Son 7 gün (referenceDate-6 .. referenceDate).
  final ActivitySummary week;

  /// İçinde bulunulan takvim ayı.
  final ActivitySummary month;

  /// Tüm geçmiş.
  final ActivitySummary total;

  /// Ritim (ritma) skoru — [0,100]; ceza / negatif katkı içermez.
  final int rhythmScore;

  /// En yeni aktiviteler (tarihe göre azalan; [HomeSummaryCalculator]'da
  /// `recentLimit` ile sınırlanır).
  final List<ActivityRecord> recent;

  @override
  List<Object?> get props => [today, week, month, total, rhythmScore, recent];
}
