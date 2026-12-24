import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/common.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';
import 'request_tile.dart';

/// Middle tab: patients see their own requests, donors and hospitals see
/// active requests within 15 km.
class RequestsScreen extends ConsumerWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    if (profile == null) return const Scaffold(body: LoadingView());

    return Scaffold(
      appBar: const BrandAppBar(),
      floatingActionButton: profile.isPatient
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/new-request'),
              icon: const Icon(Icons.add),
              label: const Text('New request'),
            )
          : null,
      body: profile.isPatient
          ? const _MyRequests()
          : _NearbyRequests(profile: profile),
    );
  }
}

class _MyRequests extends ConsumerWidget {
  const _MyRequests();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(myRequestsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        const ScreenTitle('My Requests'),
        const SizedBox(height: 16),
        AsyncView(
          value: requests,
          onRetry: () => ref.invalidate(myRequestsProvider),
          data: (list) => list.isEmpty
              ? const EmptyState(
                  icon: Icons.water_drop_outlined,
                  title: 'No requests yet',
                  message: 'Tap "New request" when you need blood.',
                )
              : Column(children: [for (final r in list) MyRequestTile(r)]),
        ),
      ],
    );
  }
}

class _NearbyRequests extends ConsumerWidget {
  const _NearbyRequests({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nearby = ref.watch(nearbyRequestsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const ScreenTitle('Emergency Requests'),
        const SizedBox(height: 4),
        Text(
          profile.isDonor
              ? 'Requests within 15 km that your blood group (${profile.bloodGroup?.label ?? '?'}) can help'
              : 'Active requests within 15 km',
          textAlign: TextAlign.center,
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 16),
        if (profile.location == null)
          EmptyState(
            icon: Icons.location_off_outlined,
            title: 'Location not set',
            message: 'Add your location to see requests near you.',
            action: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(160, 44)),
              onPressed: () => context.push('/edit-profile'),
              child: const Text('Set location'),
            ),
          )
        else
          AsyncView(
            value: nearby,
            onRetry: () => ref.invalidate(nearbyRequestsProvider),
            data: (list) => list.isEmpty
                ? const EmptyState(
                    icon: Icons.check_circle_outline,
                    title: 'No emergencies nearby',
                    message: 'We\'ll notify you as soon as someone nearby needs help.',
                  )
                : Column(
                    children: [
                      for (final n in list)
                        NearbyRequestTile(
                          request: n.request,
                          distanceKm: n.distanceKm,
                          highlight: n.request.responderIds.contains(
                            profile.uid,
                          ),
                        ),
                    ],
                  ),
          ),
      ],
    );
  }
}
