import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'activity/bloc/activity_cubit.dart';
import 'activity/data/activity_repository.dart';
import 'auth/bloc/auth_cubit.dart';
import 'auth/bloc/auth_state.dart';
import 'auth/data/auth_repository.dart';
import 'auth/presentation/screens/auth_screen.dart';
import 'core/theme/app_theme.dart';
import 'features/habits/data/repositories/dev_habit_repository.dart';
import 'features/habits/data/repositories/habit_repository.dart';
import 'features/habits/presentation/cubit/habits_cubit.dart';
import 'features/habits/presentation/screens/habits_screen.dart';
import 'features/habits/presentation/screens/statistics_screen.dart';
import 'features/habits/presentation/screens/today_screen.dart';
import 'features/onboarding/presentation/screens/onboarding_screen.dart';
import 'home/presentation/screens/home_screen.dart';
import 'profile/presentation/screens/profile_screen.dart';

class RitmaApp extends StatelessWidget {
  const RitmaApp({super.key});
  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => AuthCubit(AuthRepository())),
      BlocProvider(create: (_) => ActivityCubit(ActivityRepository())),
      BlocProvider(
        create: (_) =>
            HabitsCubit(FirestoreHabitRepository(), DevHabitRepository()),
      ),
    ],
    child: MaterialApp(
      title: 'ritma',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: const RootScreen(),
    ),
  );
}

class RootScreen extends StatelessWidget {
  const RootScreen({super.key});
  @override
  Widget build(BuildContext context) => BlocListener<AuthCubit, AuthState>(
    listener: (context, state) {
      if (state is AuthUnauthenticated) {
        context.read<ActivityCubit>().reset();
        context.read<HabitsCubit>().reset();
      }
    },
    child: BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        if (state is AuthLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (state is AuthAuthenticated) {
          return HabitSession(key: ValueKey(state.uid), state: state);
        }
        return const AuthScreen();
      },
    ),
  );
}

class HabitSession extends StatefulWidget {
  const HabitSession({super.key, required this.state});
  final AuthAuthenticated state;
  @override
  State<HabitSession> createState() => _HabitSessionState();
}

class _HabitSessionState extends State<HabitSession> {
  bool _onboarded = false;
  @override
  void initState() {
    super.initState();
    context.read<HabitsCubit>().watch(
      userId: widget.state.uid,
      development: widget.state.isDevelopment,
    );
  }

  @override
  Widget build(BuildContext context) => _onboarded
      ? const MainShell()
      : OnboardingScreen(onDone: () => setState(() => _onboarded = true));
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _index,
      children: const [
        TodayScreen(),
        HabitsScreen(),
        HomeScreen(),
        StatisticsScreen(),
        ProfileScreen(),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _index,
      onDestinationSelected: (value) => setState(() => _index = value),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.today_outlined),
          selectedIcon: Icon(Icons.today),
          label: 'Bugün',
        ),
        NavigationDestination(
          icon: Icon(Icons.checklist_outlined),
          selectedIcon: Icon(Icons.checklist),
          label: 'Alışkanlıklar',
        ),
        NavigationDestination(
          icon: Icon(Icons.directions_run_outlined),
          selectedIcon: Icon(Icons.directions_run),
          label: 'Aktivite',
        ),
        NavigationDestination(
          icon: Icon(Icons.bar_chart_outlined),
          selectedIcon: Icon(Icons.bar_chart),
          label: 'İstatistikler',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Profil',
        ),
      ],
    ),
  );
}
