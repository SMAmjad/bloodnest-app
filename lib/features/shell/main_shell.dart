import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/location_service.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';

/// Bottom navigation (Home · Requests · Profile) shared by all roles.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openPendingNotification();
      _syncDonorLocation();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncDonorLocation();
  }

  void _openPendingNotification() {
    final push = ref.read(pushServiceProvider);
    final id = push.pendingRequestId;
    if (id != null) {
      push.pendingRequestId = null;
      context.push('/request/$id');
    }
  }

  /// Keeps a donor's saved location fresh whenever the app is opened, so
  /// matching uses where they are now. Never prompts — only runs if the
  /// donor already granted permission.
  Future<void> _syncDonorLocation() async {
    final profile = ref.read(currentProfileProvider).value;
    if (profile == null || profile.role != UserRole.donor) return;
    final service = ref.read(locationServiceProvider);
    try {
      if (!await service.hasPermission()) return;
      final here = await service.currentLocation();
      final saved = profile.location;
      if (saved != null &&
          LocationService.distanceKm(saved, here) <
              AppConstants.locationUpdateThresholdKm) {
        return;
      }
      final address = await service.addressFor(here);
      await ref
          .read(profileRepositoryProvider)
          .updateLocation(profile.uid, profile.role, here, address: address);
    } catch (_) {
      // Best effort; the last saved location keeps working.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.shell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFEDEDED))),
        ),
        child: NavigationBar(
          selectedIndex: widget.shell.currentIndex,
          onDestinationSelected: (i) => widget.shell.goBranch(
            i,
            initialLocation: i == widget.shell.currentIndex,
          ),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.water_drop_outlined),
              selectedIcon: Icon(Icons.water_drop_rounded),
              label: 'Requests',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
