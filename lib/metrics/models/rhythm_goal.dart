import 'package:equatable/equatable.dart';

/// Haftalık aktivite hedefi — ritim hesabının "hedef bilgisi".
///
/// Sıfır ya da negatif hedef verilirse hesaplayıcı güvenli alt sınıra çeker
/// (bölme hatası oluşmaz, skor düşürücü davranış sergilenmez).
class RhythmGoal extends Equatable {
  const RhythmGoal({
    required this.weeklyTargetSessions,
    required this.weeklyTargetMinutes,
  });

  /// Haftalık hedef aktivite oturumu sayısı (örn. 3).
  final int weeklyTargetSessions;

  /// Haftalık hedef toplam süre (dakika, örn. 150).
  final int weeklyTargetMinutes;

  /// En az 1 olacak şekilde kırpılmış oturum hedefi.
  int get safeWeeklyTargetSessions =>
      weeklyTargetSessions < 1 ? 1 : weeklyTargetSessions;

  /// En az 1 olacak şekilde kırpılmış dakika hedefi.
  int get safeWeeklyTargetMinutes =>
      weeklyTargetMinutes < 1 ? 1 : weeklyTargetMinutes;

  @override
  List<Object?> get props => [weeklyTargetSessions, weeklyTargetMinutes];
}
