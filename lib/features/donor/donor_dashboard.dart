import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';
import '../home/home_screen.dart';

class DonorDashboard extends ConsumerWidget {
  const DonorDashboard({super.key, required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donations = ref.watch(myDonationsProvider);
    final nearbyCount = ref.watch(nearbyRequestsProvider).value?.length ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const ScreenTitle('Donor\'s Dashboard'),
        const SizedBox(height: 18),
        MissingLocationBanner(profile: profile),
        _DonorCard(profile: profile),
        const SizedBox(height: 12),
        _AvailabilityTile(profile: profile),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppColors.secondary),
          onPressed: () => context.go('/requests'),
          icon: const Icon(Icons.emergency_outlined),
          label: Text(
            nearbyCount > 0
                ? 'View Emergency Requests Nearby ($nearbyCount)'
                : 'View Emergency Requests Nearby',
          ),
        ),
        const SizedBox(height: 22),
        SectionTitle(
          'Donation History',
          trailing: TextButton.icon(
            onPressed: () => context.push('/record-donation'),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Record'),
          ),
        ),
        AsyncView(
          value: donations,
          onRetry: () => ref.invalidate(myDonationsProvider),
          data: (list) => list.isEmpty
              ? const EmptyState(
                  icon: Icons.volunteer_activism_outlined,
                  title: 'No donations recorded yet',
                  message: 'Your donations will appear here.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final d in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                Fmt.date(d.date),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                d.requestId != null
                                    ? 'Helped with 1 request'
                                    : (d.place.isEmpty
                                          ? 'Donated ${Fmt.units(d.units)}'
                                          : 'Donated at ${d.place}'),
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _DonorCard extends StatelessWidget {
  const _DonorCard({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final eligible = profile.isEligibleToDonate;
    const white70 = TextStyle(color: Colors.white70, fontSize: 13);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.water_drop_rounded,
              color: AppColors.primary,
              size: 40,
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.bloodGroup?.label ?? '—',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                const Text('Last Donation', style: white70),
                Text(
                  profile.lastDonationAt == null
                      ? 'No donation yet'
                      : Fmt.date(profile.lastDonationAt),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  eligible
                      ? 'Eligible to donate'
                      : 'Eligible from ${Fmt.date(profile.nextEligibleDate)}',
                  style: white70,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AvailabilityTile extends ConsumerStatefulWidget {
  const _AvailabilityTile({required this.profile});
  final UserProfile profile;

  @override
  ConsumerState<_AvailabilityTile> createState() => _AvailabilityTileState();
}

class _AvailabilityTileState extends ConsumerState<_AvailabilityTile> {
  bool _saving = false;

  Future<void> _toggle(bool value) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .setAvailability(widget.profile.uid, value);
    } catch (_) {
      if (mounted) {
        context.showSnack('Couldn\'t update. Try again.', error: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text(
        'Available to donate',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        widget.profile.isAvailable
            ? 'You\'ll be alerted about requests nearby'
            : 'You won\'t receive request alerts',
        style: const TextStyle(fontSize: 12),
      ),
      value: widget.profile.isAvailable,
      onChanged: _saving ? null : _toggle,
    ),
  );
}
