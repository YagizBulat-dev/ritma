import 'models/activity_record.dart';

/// Aktivite kaydetme (Firestore yazma) akışının soyut yüzeyi.
///
/// [RecordingCubit]'i Firebase'den yalıtır: cubit yalnızca bu arayüze bağımlı
/// kalır, üretimde [ActivityRepository] bu arayüzü gerçekler ve testlerde fake
/// ile değiştirilir. [id] verilirse aktivite o kimlikteki dokümana yazılır
/// (kaydedilen kaydın kimliği önceden bilinir); verilmezse otomatik üretilir.
abstract interface class ActivityStore {
  Future<void> addActivity(ActivityRecord activity, {String? id});
}
