import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';
import '../../providers/session.dart';
import 'profile_photo.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    final email = ref.watch(authStateProvider).value?.email ?? '';
    if (profile == null) return const Scaffold(body: LoadingView());

    return Scaffold(
      appBar: const BrandAppBar(),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const ScreenTitle('Profile'),
          const SizedBox(height: 12),
          _Header(profile: profile, email: email),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _RoleCard(profile: profile),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    children: [
                      _MenuTile(
                        icon: Icons.edit_outlined,
                        label: 'Edit profile',
                        onTap: () => context.push('/edit-profile'),
                      ),
                      const Divider(),
                      _MenuTile(
                        icon: Icons.settings_outlined,
                        label: 'Settings',
                        onTap: () => context.push('/settings'),
                      ),
                      const Divider(),
                      _MenuTile(
                        icon: Icons.help_outline,
                        label: 'Help & FAQ',
                        onTap: () => context.push('/help'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Log out?',
                      message: 'You will stop receiving request alerts on this phone.',
                      confirmLabel: 'Log out',
                    );
                    if (ok) await signOutUser(ref);
                  },
                  child: const Text('Logout'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile, required this.email});
  final UserProfile profile;
  final String email;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topCenter,
    children: [
      Container(height: 80, color: AppColors.secondary),
      Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 50),
        padding: const EdgeInsets.fromLTRB(16, 70, 16, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Text(
              profile.displayName,
              textAlign: TextAlign.center,
              style: context.text.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (email.isNotEmpty)
              Text(
                email,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            Text(
              profile.phone,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      Positioned(
        top: 4,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: EditableAvatar(profile: profile),
        ),
      ),
    ],
  );
}

class _RoleCard extends ConsumerWidget {
  const _RoleCard({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = profile;
    final Widget details;
    if (p.isDonor) {
      details = Row(
        children: [
          Text(
            p.bloodGroup?.label ?? '',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          Text('${p.donationCount} Donation${p.donationCount == 1 ? '' : 's'}'),
        ],
      );
    } else if (p.isHospital) {
      details = Text(p.hospitalName ?? '', overflow: TextOverflow.ellipsis);
    } else {
      final last = ref.watch(myRequestsProvider).value?.firstOrNull;
      details = Text(
        last == null
            ? '${p.bloodGroup?.label ?? ''} • No requests yet'
            : 'Last request: ${last.bloodGroup.label}, '
                  '${Fmt.units(last.units)} • ${Fmt.date(last.createdAt)}',
        overflow: TextOverflow.ellipsis,
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Pill(
                label: p.role.label,
                foreground: Colors.white,
                background: AppColors.secondary,
              ),
              const SizedBox(width: 12),
              Expanded(child: details),
            ],
          ),
          if (p.address.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    p.address,
                    style: const TextStyle(color: AppColors.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: AppColors.textPrimary),
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
