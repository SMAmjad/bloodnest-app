import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';
import '../requests/request_tile.dart';

class PatientDashboard extends ConsumerWidget {
  const PatientDashboard({super.key, required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(myRequestsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(myRequestsProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          ScreenTitle(
            'Patient\'s Dashboard',
            subtitle: 'Welcome, ${profile.firstName}',
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FilledButton.icon(
              onPressed: () => context.push('/new-request'),
              icon: const Icon(Icons.add_alert_rounded),
              label: const Text('Post Emergency Blood Request'),
            ),
          ),
          const SizedBox(height: 22),
          const SectionTitle('Your Requests'),
          AsyncView(
            value: requests,
            onRetry: () => ref.invalidate(myRequestsProvider),
            data: (list) {
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.water_drop_outlined,
                  title: 'No requests yet',
                  message:
                      'Post a request and we\'ll alert compatible donors and '
                      'hospitals within 15 km.',
                );
              }
              final active = list.where((r) => r.status.isActive).toList();
              return Column(
                children: [
                  for (final r in list.take(5)) MyRequestTile(r),
                  if (list.length > 5)
                    TextButton(
                      onPressed: () => context.go('/requests'),
                      child: const Text('See all requests'),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.primaryDark),
                    ),
                    onPressed: active.isEmpty
                        ? null
                        : () => context.push(
                            '/request/${active.first.id}/matches',
                          ),
                    child: Text(
                      active.isEmpty
                          ? 'No active request to match'
                          : 'View Matched Donors / Hospitals',
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
