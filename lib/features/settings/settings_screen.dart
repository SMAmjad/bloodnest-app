import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';
import '../../providers/session.dart';

final _versionProvider = FutureProvider<String>((_) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (${info.buildNumber})';
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsEnabledProvider).value ?? true;
    final version = ref.watch(_versionProvider).value ?? '';
    final uid = ref.watch(currentUidProvider);
    final hasPassword = ref.watch(hasPasswordProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('SETTINGS')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                children: [
                  // Google / Apple accounts have no password to change.
                  if (hasPassword) ...[
                    ListTile(
                      title: const Text(
                        'Change Password',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/settings/password'),
                    ),
                    const Divider(indent: 16, endIndent: 16),
                  ],
                  SwitchListTile(
                    title: const Text(
                      'Notifications',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text('Emergency request alerts near you'),
                    value: notifications,
                    onChanged: uid == null
                        ? null
                        : (v) => ref
                              .read(profileRepositoryProvider)
                              .setNotificationsEnabled(uid, v),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    title: const Text(
                      'Privacy Policy',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/legal/privacy'),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    title: const Text(
                      'Terms of Use',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/legal/terms'),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    title: const Text(
                      'App Version',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(version),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    title: const Text(
                      'Delete account',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    subtitle: const Text(
                      'Permanently remove your account and data',
                    ),
                    onTap: () => _deleteAccount(context, ref),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                ),
                onPressed: () async {
                  await signOutUser(ref);
                },
                child: const Text('Logout'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final hasPassword = ref.read(hasPasswordProvider);
    final password = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'This permanently deletes your profile, photo, notifications '
              'and donation history, and cancels your active requests. ${hasPassword ? 'Enter your password to confirm.' : 'You will be asked to confirm with your Google / Apple account.'}',
            ),
            if (hasPassword) ...[
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(hintText: 'Password'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 44),
              backgroundColor: AppColors.primaryDark,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    final pass = password.text;
    password.dispose();
    if (confirmed != true || (hasPassword && pass.isEmpty)) return;

    final push = ref.read(pushServiceProvider);
    final uid = ref.read(currentUidProvider);
    try {
      await push.unregisterUser();
      await ref
          .read(authRepositoryProvider)
          .deleteAccount(password: hasPassword ? pass : null);
    } catch (e) {
      // Still signed in (e.g. wrong password): keep receiving alerts.
      if (uid != null) await push.registerUser(uid);
      if (context.mounted) context.showSnack(e.toString(), error: true);
    }
  }
}
