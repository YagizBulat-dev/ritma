import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/widgets/status_views.dart';
import '../../bloc/activity_cubit.dart';
import '../../bloc/activity_state.dart';
import '../../data/models/activity_record.dart';
import '../screens/activity_detail_screen.dart';
import '../screens/recording_screen.dart';
import '../widgets/activity_list_tile.dart';

/// Aktiviteler sekmesi: tür filtresi (tümü / koşu / yürüyüş / bisiklet),
/// loading / empty / error durumları ve detay navigasyonu.
///
/// Liste [ActivityCubit]'in canlı akışından gelir; yeni bir kayıt
/// tamamlandığında otomatik güncellenir.
class ActivityListScreen extends StatelessWidget {
  const ActivityListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Aktiviteler')),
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
          if (state is ActivityLoaded) {
            return _ActivityListBody(state: state);
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _ActivityListBody extends StatelessWidget {
  const _ActivityListBody({required this.state});

  final ActivityLoaded state;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => context.read<ActivityCubit>().refresh(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _FilterBar(state: state)),
          if (state.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyStateView(
                icon: Icons.route_outlined,
                title: 'Burada aktivite yok',
                message:
                    'Koşu, yürüyüş ya da bisiklet kaydını bitirdiğinde '
                    'aktiviten bu listede görünecek.',
                actionLabel: 'Hızlı Başlat',
                onAction: () => _openRecording(context),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              sliver: SliverList.builder(
                itemCount: state.visible.length,
                itemBuilder: (context, index) {
                  final record = state.visible[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ActivityListTile(
                      record: record,
                      onTap: () => _openDetail(context, record),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  void _openDetail(BuildContext context, ActivityRecord record) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityDetailScreen(record: record),
      ),
    );
  }

  void _openRecording(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const RecordingScreen()));
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.state});

  final ActivityLoaded state;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final filter in ActivityTypeFilter.values) ...[
              ChoiceChip(
                label: Text(filter.label),
                selected: state.filter == filter,
                onSelected: (_) =>
                    context.read<ActivityCubit>().setFilter(filter),
              ),
              if (filter != ActivityTypeFilter.values.last)
                const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }
}
