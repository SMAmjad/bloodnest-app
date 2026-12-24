import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/launcher_service.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../models/misc_models.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';

/// Contact card for a donor or hospital.
class ContactScreen extends ConsumerWidget {
  const ContactScreen({super.key, required this.uid, this.match});
  final String uid;
  final MatchResult? match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = match != null
        ? AsyncValue<UserProfile?>.data(match!.profile)
        : ref.watch(profileByIdProvider(uid));
    final me = ref.watch(currentProfileProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('CONTACT')),
      body: AsyncView(
        value: profile,
        onRetry: () => ref.invalidate(profileByIdProvider(uid)),
        data: (p) {
          if (p == null) {
            return const EmptyState(
              icon: Icons.person_off_outlined,
              title: 'User not found',
            );
          }
          final km =
              match?.distanceKm ??
              (me?.location != null && p.location != null
                  ? LocationService.distanceKm(me!.location!, p.location!)
                  : null);
          return _ContactBody(profile: p, distanceKm: km);
        },
      ),
    );
  }
}

class _ContactBody extends StatelessWidget {
  const _ContactBody({required this.profile, this.distanceKm});
  final UserProfile profile;
  final double? distanceKm;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      children: [
        Center(
          child: InitialsAvatar(
            initials: p.initials,
            radius: 64,
            hospital: p.isHospital,
            photoUrl: p.photoUrl,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          p.displayName,
          textAlign: TextAlign.center,
          style: context.text.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Pill(
            label: p.isHospital ? 'Hospital' : (p.bloodGroup?.label ?? 'Donor'),
            foreground: Colors.white,
            background: AppColors.secondary,
          ),
        ),
        const SizedBox(height: 24),
        if (p.address.isNotEmpty)
          _InfoRow(icon: Icons.location_on, text: p.address),
        if (distanceKm != null)
          _InfoRow(icon: Icons.near_me, text: Fmt.km(distanceKm!)),
        if (p.isDonor)
          _InfoRow(
            icon: Icons.water_drop,
            text: p.lastDonationAt == null
                ? 'No recorded donations yet'
                : 'Last donated ${Fmt.date(p.lastDonationAt)} • '
                      '${p.donationCount} donation${p.donationCount == 1 ? '' : 's'}',
          ),
        if (p.isHospital)
          _InfoRow(
            icon: Icons.inventory_2_outlined,
            text: '${Fmt.units(p.totalStock)} of blood in stock',
          ),
        if (p.createdAt != null)
          _InfoRow(
            icon: Icons.verified_user_outlined,
            text: 'Member since ${Fmt.date(p.createdAt)}',
          ),
        const SizedBox(height: 24),
        _BigButton(
          icon: Icons.call,
          label: 'Call',
          onTap: () => Launcher.call(p.phone),
        ),
        const SizedBox(height: 12),
        _BigButton(
          icon: Icons.sms,
          label: 'SMS',
          onTap: () => Launcher.sms(
            p.phone,
            body: 'Hi, I found you on BloodNest. I urgently need blood.',
          ),
        ),
        if (p.location != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.secondary,
              side: const BorderSide(color: AppColors.secondary),
            ),
            onPressed: () => Launcher.directions(
              p.location!.latitude,
              p.location!.longitude,
            ),
            icon: const Icon(Icons.directions),
            label: const Text('Directions'),
          ),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Icon(icon, color: AppColors.secondary, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 16))),
      ],
    ),
  );
}

class _BigButton extends StatelessWidget {
  const _BigButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: const Color(0xFF1F5BB8),
      minimumSize: const Size.fromHeight(54),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      textStyle: context.text.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    onPressed: onTap,
    icon: Icon(icon, size: 26),
    label: Text(label),
  );
}
