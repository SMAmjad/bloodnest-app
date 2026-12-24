import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../models/blood_group.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';
import '../home/home_screen.dart';
import '../requests/request_tile.dart';

class HospitalDashboard extends ConsumerWidget {
  const HospitalDashboard({super.key, required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nearby = ref.watch(nearbyRequestsProvider);
    final activeCount = nearby.value?.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const ScreenTitle('Hospital\'s Dashboard'),
        if (profile.hospitalName?.isNotEmpty ?? false)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              profile.hospitalName!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        const SizedBox(height: 18),
        MissingLocationBanner(profile: profile),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _Stat(
                  label: 'Active requests',
                  value: activeCount == null ? '–' : '$activeCount',
                ),
                const VerticalDivider(),
                _Stat(label: 'Available stock', value: '${profile.totalStock}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.secondary,
            minimumSize: const Size.fromHeight(44),
          ),
          onPressed: () => context.push('/inventory'),
          child: const Text('Update Blood Inventory'),
        ),
        const SizedBox(height: 18),
        const SectionTitle('Blood Inventory'),
        _InventoryTable(profile: profile),
        const SizedBox(height: 18),
        SectionTitle(
          'Nearby Patient Requests',
          trailing: TextButton(
            onPressed: () => context.go('/requests'),
            child: const Text('See all'),
          ),
        ),
        AsyncView(
          value: nearby,
          onRetry: () => ref.invalidate(nearbyRequestsProvider),
          data: (list) => list.isEmpty
              ? const EmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'No active requests nearby',
                  message: 'Requests within 15 km will show up here.',
                )
              : Column(
                  children: [
                    for (final n in list.take(5))
                      NearbyRequestTile(
                        request: n.request,
                        distanceKm: n.distanceKm,
                        highlight: n.request.responderIds.contains(profile.uid),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _InventoryTable extends StatelessWidget {
  const _InventoryTable({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    const head = TextStyle(fontWeight: FontWeight.w600);
    Widget row(String a, String b, {TextStyle? style, Color? color}) =>
        Container(
          color: color,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(child: Text(a, style: style)),
              Expanded(
                child: Text(b, style: style, textAlign: TextAlign.center),
              ),
            ],
          ),
        );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          row(
            'Blood Group',
            'Units Available',
            style: head,
            color: AppColors.surfaceMuted,
          ),
          for (final g in BloodGroup.values) ...[
            const Divider(),
            row(
              g.label,
              '${profile.inventory[g] ?? 0}',
              style: (profile.inventory[g] ?? 0) == 0
                  ? const TextStyle(color: AppColors.primary)
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}
