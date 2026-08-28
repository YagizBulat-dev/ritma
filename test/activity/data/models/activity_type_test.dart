import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/data/models/activity_type.dart';

void main() {
  group('ActivityType', () {
    test('üç tür vardır: run, walk, bike', () {
      expect(ActivityType.values, [
        ActivityType.run,
        ActivityType.walk,
        ActivityType.bike,
      ]);
    });

    test('key değerleri kararlı ve serileştirilebilir', () {
      expect(ActivityType.run.key, 'run');
      expect(ActivityType.walk.key, 'walk');
      expect(ActivityType.bike.key, 'bike');
    });

    test('fromKey bilinen anahtarları çözer', () {
      expect(ActivityTypeX.fromKey('run'), ActivityType.run);
      expect(ActivityTypeX.fromKey('walk'), ActivityType.walk);
      expect(ActivityTypeX.fromKey('bike'), ActivityType.bike);
    });

    test('fromKey bilinmeyen/null anahtarı run varsayılanına çözer', () {
      expect(ActivityTypeX.fromKey('swim'), ActivityType.run);
      expect(ActivityTypeX.fromKey(null), ActivityType.run);
    });

    test('her türün pozitif MET değeri vardır', () {
      for (final type in ActivityType.values) {
        expect(type.metValue, greaterThan(0));
      }
    });

    test('MET değerleri beklendiği gibi', () {
      expect(ActivityType.walk.metValue, closeTo(3.5, 0.001));
      expect(ActivityType.run.metValue, closeTo(9.8, 0.001));
      expect(ActivityType.bike.metValue, closeTo(7.5, 0.001));
    });

    test('etiketler Türkçe ve boş değil', () {
      expect(ActivityType.run.label, 'Koşu');
      expect(ActivityType.walk.label, 'Yürüyüş');
      expect(ActivityType.bike.label, 'Bisiklet');
    });
  });
}
