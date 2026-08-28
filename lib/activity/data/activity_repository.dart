import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'activity_reader.dart';
import 'activity_store.dart';
import 'models/activity_record.dart';

/// Outdoor aktiviteleri için user-scoped Firestore erişimi.
///
/// Yol: `activities/{id}` — doküman kimliği `addActivity`'de otomatik
/// üretilir. Tüm sorgular `userId == currentUser.uid` filtresiyle izole
/// edilir (Firestore kurallarıyla da güvence altına alınması beklenir).
///
/// Rota noktaları, doküman boyutu sınırına (1 MiB) dikkat edilerek **gömülü
/// liste** olarak yazılır; [ActivityRecord.kMaxEmbeddedPoints] aşımında eşit
/// adımlı örnekleme yapılır ve `pointsSampled` bayrağı set edilir.
class ActivityRepository implements ActivityStore, ActivityReader {
  ActivityRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Aktivitelerin Firestore koleksiyon yolu.
  static const String activitiesCollection = 'activities';

  CollectionReference<Map<String, dynamic>> get _activities =>
      _firestore.collection(activitiesCollection);

  String? get _uid => _auth.currentUser?.uid;

  /// Mevcut kullanıcının aktivitelerini en yeniden eskiye canlı dinler.
  /// Kullanıcı girişi yoksa boş akış döner.
  @override
  Stream<List<ActivityRecord>> watchActivities() {
    final uid = _uid;
    if (uid == null) return const Stream.empty();
    return _activities
        .where('userId', isEqualTo: uid)
        .orderBy('startedAt', descending: true)
        .snapshots()
        .map(_fromSnapshot);
  }

  /// Mevcut kullanıcının aktivitelerini çeker. [from]/[to] verilirse
  /// `startedAt` bu aralıkta (uçlar dahil) olan kayıtlar döner.
  @override
  Future<List<ActivityRecord>> fetchActivities({
    DateTime? from,
    DateTime? to,
  }) async {
    final uid = _uid;
    if (uid == null) return const [];
    var query = _activities.where('userId', isEqualTo: uid);
    if (from != null) {
      query = query.where(
        'startedAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(from),
      );
    }
    if (to != null) {
      query = query.where(
        'startedAt',
        isLessThanOrEqualTo: Timestamp.fromDate(to),
      );
    }
    final snapshot = await query.get();
    return _fromSnapshot(snapshot);
  }

  /// Tek bir aktiviteyi kimliğine göre getirir; yoksa null.
  Future<ActivityRecord?> fetchActivity(String id) async {
    final doc = await _activities.doc(id).get();
    if (!doc.exists) return null;
    return ActivityRecord.fromJson({...doc.data()!, 'id': doc.id});
  }

  /// Yeni bir aktivite yazar. Doküman kimliği verilmezse otomatik üretilir;
  /// [id] verilirse aktivite o kimlikteki dokümana yazılır (kaydedilen kaydın
  /// kimliği önceden bilinir, örn. RecordingCubit akışı). Rota noktaları sınır
  /// aşımında örneklenerek gömülü liste olarak saklanır.
  @override
  Future<void> addActivity(ActivityRecord activity, {String? id}) async {
    final uid = _uid;
    if (uid == null) throw StateError('Kullanıcı girişi yok');
    final reference = (id == null || id.isEmpty)
        ? _activities.doc()
        : _activities.doc(id);
    var toWrite = activity;
    if (activity.points.length > ActivityRecord.kMaxEmbeddedPoints) {
      toWrite = activity.copyWith(
        points: ActivityRecord.downsamplePoints(activity.points),
        pointsSampled: true,
      );
    }
    await reference.set(toWrite.toJson());
  }

  /// Mevcut bir aktiviteyi günceller (upsert). `id` boşsa hata fırlatır.
  Future<void> updateActivity(ActivityRecord activity) async {
    if (activity.id.isEmpty) {
      throw ArgumentError('updateActivity: id boş olamaz');
    }
    await _activities
        .doc(activity.id)
        .set(activity.toJson(), SetOptions(merge: true));
  }

  /// Aktiviteleri siler.
  Future<void> deleteActivity(String id) async {
    if (id.isEmpty) throw ArgumentError('deleteActivity: id boş olamaz');
    await _activities.doc(id).delete();
  }

  List<ActivityRecord> _fromSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    return snapshot.docs
        .map((doc) => ActivityRecord.fromJson({...doc.data(), 'id': doc.id}))
        .toList();
  }
}
