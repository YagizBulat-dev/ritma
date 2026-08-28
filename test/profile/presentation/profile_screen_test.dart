import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/bloc/activity_cubit.dart';
import 'package:ritma/activity/data/activity_reader.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/auth/bloc/auth_cubit.dart';
import 'package:ritma/auth/bloc/auth_state.dart';
import 'package:ritma/auth/data/auth_gateway.dart';
import 'package:ritma/profile/presentation/screens/profile_screen.dart';

class FakeActivityReader implements ActivityReader {
  final StreamController<List<ActivityRecord>> controller =
      StreamController<List<ActivityRecord>>.broadcast();

  @override
  Stream<List<ActivityRecord>> watchActivities() => controller.stream;

  @override
  Future<List<ActivityRecord>> fetchActivities({
    DateTime? from,
    DateTime? to,
  }) async {
    return const [];
  }
}

class FakeAuthGateway implements AuthGateway {
  final StreamController<AuthUser?> controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser current = const AuthUser(uid: 'u1', email: 'test@ritma.app');
  bool signedOut = false;
  bool failSignOut = false;

  @override
  Stream<AuthUser?> get authStateChanges => controller.stream;

  @override
  AuthUser? get currentUser => current;

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    return current;
  }

  @override
  Future<AuthUser> register({
    required String email,
    required String password,
  }) async {
    return current;
  }

  @override
  Future<void> signOut() async {
    if (failSignOut) throw Exception('signout failed');
    signedOut = true;
    controller.add(null);
  }
}

ActivityRecord _record(String id, ActivityType type) {
  final now = DateTime.now();
  final startedAt = DateTime(now.year, now.month, now.day, 7, 0);
  return ActivityRecord(
    id: id,
    userId: 'u1',
    type: type,
    startedAt: startedAt,
    duration: const Duration(minutes: 30),
    distanceMeters: 5000,
    avgSpeedKmh: 10,
    calories: 360,
    createdAt: startedAt,
  );
}

void main() {
  late FakeActivityReader reader;
  late ActivityCubit activityCubit;
  late FakeAuthGateway authGateway;
  late AuthCubit authCubit;

  setUp(() {
    reader = FakeActivityReader();
    activityCubit = ActivityCubit(reader);
    authGateway = FakeAuthGateway();
    authCubit = AuthCubit(authGateway);
  });

  tearDown(() async {
    await activityCubit.close();
    await authCubit.close();
    await reader.controller.close();
    await authGateway.controller.close();
  });

  Future<void> pumpProfile(
    WidgetTester tester,
    List<ActivityRecord> records,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    authGateway.controller.add(authGateway.current); // oturum açık
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: activityCubit),
          BlocProvider.value(value: authCubit),
        ],
        child: MaterialApp(home: const ProfileScreen()),
      ),
    );
    activityCubit.watch();
    reader.controller.add(records);
    await tester.pump();
    await tester.pump();
  }

  group('ProfileScreen', () {
    testWidgets('kullanıcı bilgileri ve e-posta gösterilir', (tester) async {
      await pumpProfile(tester, []);

      expect(find.text('Profil'), findsOneWidget);
      expect(find.text('test@ritma.app'), findsOneWidget);
      expect(find.text('Ritma Kullanıcısı'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('toplam ve tür bazlı istatistikler gösterilir', (tester) async {
      await pumpProfile(tester, [
        _record('r1', ActivityType.run),
        _record('r2', ActivityType.run),
        _record('w1', ActivityType.walk),
      ]);

      expect(find.text('Toplam'), findsOneWidget);
      expect(find.text('Tür Bazlı İstatistikler'), findsOneWidget);
      expect(find.text('3'), findsOneWidget); // toplam aktivite sayısı
      expect(find.text('Koşu'), findsOneWidget);
      expect(find.text('Yürüyüş'), findsOneWidget);
      expect(find.textContaining('2 aktivite'), findsOneWidget); // koşu satırı
      expect(tester.takeException(), isNull);
    });

    testWidgets('çıkış onayından sonra signOut çağrılır', (tester) async {
      await pumpProfile(tester, []);

      expect(authGateway.signedOut, isFalse);

      await tester.tap(find.text('Çıkış yap'));
      await tester.pump();
      await tester.pump();

      expect(
        find.text('Oturumunu kapatmak istediğinden emin misin?'),
        findsOneWidget,
      );

      // Dialog'daki onay (FilledButton) ile gerçek çıkışı tetikle.
      await tester.tap(find.widgetWithText(FilledButton, 'Çıkış yap'));
      await tester.pump();
      await tester.pump();

      expect(authGateway.signedOut, isTrue);
      expect(authCubit.state, isA<AuthUnauthenticated>());
    });

    testWidgets('çıkış onayı iptal edilirse signOut çağrılmaz', (tester) async {
      await pumpProfile(tester, []);

      await tester.tap(find.text('Çıkış yap'));
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text('Vazgeç'));
      await tester.pump();

      expect(authGateway.signedOut, isFalse);
    });
  });
}
