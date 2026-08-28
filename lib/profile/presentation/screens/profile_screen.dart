import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../activity/bloc/activity_cubit.dart';
import '../../../activity/bloc/activity_state.dart';
import '../../../activity/data/models/activity_record.dart';
import '../../../activity/data/models/activity_type.dart';
import '../../../activity/presentation/activity_formatters.dart';
import '../../../activity/presentation/activity_type_icons.dart';
import '../../../auth/bloc/auth_cubit.dart';
import '../../../auth/bloc/auth_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_views.dart';
import '../../../metrics/calculators/summary_calculator.dart';
import '../../../metrics/calculators/type_summary_calculator.dart';
import '../../../metrics/models/activity_summary.dart';
import '../../../metrics/models/type_activity_summary.dart';

/// Profil sekmesi: kullanıcı bilgileri (e-posta), toplam aktivite / mesafe /
/// süre, tür bazlı istatistikler ve çıkış.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: BlocBuilder<ActivityCubit, ActivityState>(
        builder: (context, state) {
          if (state is ActivityLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is ActivityError) {
            return CenteredErrorView(
              message: state.message,
              onRetry: () => context.read<ActivityCubit>().refresh(),
            );
          }
          final records = state is ActivityLoaded
              ? state.activities
              : const <ActivityRecord>[];
          return RefreshIndicator(
            onRefresh: () => context.read<ActivityCubit>().refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                const _UserCard(),
                const SizedBox(height: 20),
                _SectionTitle('Toplam'),
                const SizedBox(height: 8),
                _TotalCard(summary: calculateActivitySummary(records)),
                const SizedBox(height: 20),
                _SectionTitle('Tür Bazlı İstatistikler'),
                const SizedBox(height: 8),
                _TypeStatsCard(typeSummary: calculateTypeSummary(records)),
                const SizedBox(height: 24),
                _SignOutButton(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        final email = state is AuthAuthenticated ? state.email : null;
        final displayName = _displayNameFromEmail(email);
        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.teal.withValues(alpha: 0.16),
                  child: Text(
                    displayName,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppColors.teal,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ritma Kullanıcısı',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email ?? 'E-posta bilgisi yok',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _displayNameFromEmail(String? email) {
    if (email == null || !email.contains('@')) return 'R';
    final local = email.split('@').first.trim();
    if (local.isEmpty) return 'R';
    return local.substring(0, 1).toUpperCase();
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.summary});

  final ActivitySummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: _stat(
                context,
                Icons.check_circle_outline,
                '${summary.activityCount}',
                'Aktivite',
              ),
            ),
            _divider(scheme),
            Expanded(
              child: _stat(
                context,
                Icons.route_outlined,
                formatDistanceMeters(summary.totalDistanceMeters),
                'Mesafe',
              ),
            ),
            _divider(scheme),
            Expanded(
              child: _stat(
                context,
                Icons.schedule,
                formatActivityDuration(summary.totalDuration),
                'Süre',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(
    BuildContext context,
    IconData icon,
    String value,
    String label,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Icon(icon, size: 20, color: AppColors.teal),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _divider(ColorScheme scheme) {
    return Container(
      width: 1,
      height: 36,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: scheme.outlineVariant.withValues(alpha: 0.6),
    );
  }
}

class _TypeStatsCard extends StatelessWidget {
  const _TypeStatsCard({required this.typeSummary});

  final TypeActivitySummary typeSummary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (typeSummary.isEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Henüz kayıtlı aktivite yok; tür bazlı istatistikler burada '
            'toplanacak.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (final entry in typeSummary.sortedByDistance) ...[
              _TypeRow(entry: entry),
              if (entry != typeSummary.sortedByDistance.last)
                const Divider(height: 20),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypeRow extends StatelessWidget {
  const _TypeRow({required this.entry});

  final TypeActivityAggregate entry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(activityTypeIcon(entry.type), size: 22, color: AppColors.teal),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.type.label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${entry.count} aktivite · ${formatActivityDuration(entry.duration)}',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        Text(
          formatDistanceMeters(entry.distanceMeters),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _SignOutButton extends StatelessWidget {
  const _SignOutButton();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, state) {
        final isLoading = state is AuthLoading;
        return OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            foregroundColor: Theme.of(context).colorScheme.error,
            side: BorderSide(
              color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5),
            ),
          ),
          onPressed: isLoading ? null : () => _confirmSignOut(context),
          icon: const Icon(Icons.logout),
          label: const Text('Çıkış yap'),
        );
      },
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Çıkış yap?'),
        content: const Text('Oturumunu kapatmak istediğinden emin misin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<AuthCubit>().signOut();
    }
  }
}
