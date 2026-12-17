import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ritma/activity/bloc/activity_cubit.dart';
import 'package:ritma/activity/data/activity_reader.dart';
import 'package:ritma/activity/data/models/activity_record.dart';
import 'package:ritma/activity/data/models/activity_type.dart';
import 'package:ritma/activity/presentation/screens/activity_list_screen.dart';
import 'package:ritma/app.dart';
import 'package:ritma/auth/bloc/auth_cubit.dart';
import 'package:ritma/auth/data/auth_gateway.dart';
import 'package:ritma/features/habits/data/models/check_in.dart';
import 'package:ritma/features/habits/data/models/habit.dart';
import 'package:ritma/features/habits/data/repositories/habit_repository.dart';
import 'package:ritma/features/habits/presentation/cubit/habits_cubit.dart';
import 'package:ritma/home/presentation/screens/home_screen.dart';
import 'package:ritma/metrics/presentation/screens/metrics_screen.dart';

class _FakeActivityReader implements ActivityReader {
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

class _FakeAuthGateway implements AuthGateway {
  @override
  Stream<AuthUser?> get authStateChanges => const Stream<AuthUser?>.empty();

  @override
  AuthUser? get currentUser =>
      const AuthUser(uid: 'u1', email: 'test@ritma.app');

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    return currentUser!;
  }

  @override
  Future<AuthUser> register({
    required String email,
    required String password,
  }) async {
    return currentUser!;
  }

  @override
  Future<void> signOut() async {}
}

class _FakeHabitGateway implements HabitGateway {
  @override
  Stream<List<Habit>> watchHabits(String userId) =>
      const Stream<List<Habit>>.empty();

  @override
  Stream<List<CheckIn>> watchCheckIns(String userId) =>
      const Stream<List<CheckIn>>.empty();

  @override
  Future<void> saveHabit(Habit habit) async {}

  @override
  Future<void> deleteHabit({required String userId, required String id}) async {}

  @override
  Future<void> toggleCheckIn({
    required String userId,
    required String habitId,
    required DateTime date,
  }) async {}

  @override
  Future<void> updateCheckInNote({
    required String userId,
    required String habitId,
    required DateTime date,
    required String note,
  }) async {}
}

ActivityRecord _record(String id, ActivityType type) {
  final now = DateTime.now();
  final startedAt = DateTime(now.year, now.month, now.day, 7);
  return ActivityRecord(
    id: id,
    userId: 'u1',
    type: type,
    title: '$id aktivitesi',
    startedAt: startedAt,
    duration: const Duration(minutes: 30),
    distanceMeters: 5000,
    avgSpeedKmh: 10,
    calories: 360,
    createdAt: startedAt,
  );
}

void main() {
  late _FakeActivityReader reader;
  late ActivityCubit activityCubit;
  late AuthCubit authCubit;
  late HabitsCubit habitsCubit;

  setUp(() {
    reader = _FakeActivityReader();
    activityCubit = ActivityCubit(reader);
    authCubit = AuthCubit(_FakeAuthGateway());
    habitsCubit = HabitsCubit(_FakeHabitGateway(), _FakeHabitGateway());
  });

  tearDown(() async {
    await activityCubit.close();
    await authCubit.close();
    await habitsCubit.close();
    await reader.controller.close();
  });

  Future<void> pumpShell(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthCubit>.value(value: authCubit),
          BlocProvider<ActivityCubit>.value(value: activityCubit),
          BlocProvider<HabitsCubit>.value(value: habitsCubit),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    activityCubit.watch();
    reader.controller.add([_record('r1', ActivityType.run)]);
    await tester.pumpAndSettle();
  }

  group('MainShell', () {
    testWidgets('beş sekme içerir ve Aktivite sekmesi HomeScreen gösterir', (
      tester,
    ) async {
      await pumpShell(tester);

      expect(find.byType(NavigationDestination), findsNWidgets(5));
      final navBar = find.byType(NavigationBar);
      for (final label in [
        'Bugün',
        'Alışkanlıklar',
        'Aktivite',
        'İstatistikler',
        'Profil',
      ]) {
        expect(
          find.descendant(of: navBar, matching: find.text(label)),
          findsOneWidget,
        );
      }
      // Aktivite sekmesi seçilmeden HomeScreen görünür değildir.
      expect(find.byType(HomeScreen), findsNothing);

      await tester.tap(find.text('Aktivite'));
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Ana Sayfa'), findsOneWidget);
      expect(find.text('Ritim Skoru'), findsOneWidget);
      expect(find.text('r1 aktivitesi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('HomeScreen AppBar metrikler ve tüm aktiviteler ekranlarını açar', (
      tester,
    ) async {
      await pumpShell(tester);

      await tester.tap(find.text('Aktivite'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Metrikler'));
      await tester.pumpAndSettle();

      expect(find.byType(MetricsScreen), findsOneWidget);
      expect(find.text('Metrikler'), findsOneWidget);
      expect(tester.takeException(), isNull);

      Navigator.of(tester.element(find.byType(MetricsScreen))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Tüm Aktiviteler'));
      await tester.pumpAndSettle();

      expect(find.byType(ActivityListScreen), findsOneWidget);
      expect(find.text('Aktiviteler'), findsOneWidget);
      expect(find.text('r1 aktivitesi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
