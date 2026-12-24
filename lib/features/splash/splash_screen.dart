import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';
import '../../providers/session.dart';

/// Shown while the session and profile load. If the profile can't be loaded
/// it offers a way out instead of spinning forever.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Timer? _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final signedIn = ref.watch(currentUidProvider) != null;
    final stuck =
        signedIn && (profile.hasError || (_slow && profile.value == null));

    return Scaffold(
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              const Spacer(flex: 3),
              const AppLogo(height: 104),
              const Spacer(flex: 2),
              if (stuck) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'We couldn\'t load your account. Check your internet '
                    'connection, or sign out and sign in again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 48),
                  child: Column(
                    children: [
                      FilledButton(
                        onPressed: () => ref.invalidate(currentProfileProvider),
                        child: const Text('Retry'),
                      ),
                      TextButton(
                        onPressed: () => signOutUser(ref),
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                ),
              ] else
                const SizedBox.square(
                  dimension: 34,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.textSecondary,
                  ),
                ),
              const SizedBox(height: 64),
            ],
          ),
        ),
      ),
    );
  }
}
