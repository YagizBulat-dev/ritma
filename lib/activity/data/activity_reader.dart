import 'models/activity_record.dart';

/// Kullanıcı aktivitelerini okuma (listeleme / sorgulama) soyut yüzeyi.
///
/// [ActivityCubit]'i Firebase'den yalıtır: cubit yalnızca bu arayüze bağımlı
/// kalır, üretimde [ActivityRepository], testlerde ise fake gerçeklenir.
///
/// # Sosyal özellikler (ileriye dönük sınırlar)
/// Bu fazda users / friends / activity visibility uygulanmaz; ancak arayüz
/// kullanıcı-scope'lu varsayılanı korur. Gelecekte arkadaş görünürlüğü gibi
/// özellikler `ActivityRecord` modeli ve repository sorguları genişletilerek
/// eklenir; cubit/UI katmanı bu yüzey değişmeden çalışmaya devam eder.
abstract interface class ActivityReader {
  /// Mevcut kullanıcının aktivitelerini en yeniden eskiye canlı dinler.
  ///
  /// Kayıt tamamlandığında Firestore snapshot'ı tetiklenir ve liste otomatik
  /// güncellenir (shell / ana sayfa özetleri dahil). Kullanıcı girişi yoksa
  /// boş akış döner.
  Stream<List<ActivityRecord>> watchActivities();

  /// Mevcut kullanıcının aktivitelerini çeker. [from]/[to] verilirse
  /// `startedAt` bu aralıkta (uçlar dahil) olan kayıtlar döner.
  Future<List<ActivityRecord>> fetchActivities({DateTime? from, DateTime? to});
}
