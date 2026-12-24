import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'providers/providers.dart';
import 'router/app_router.dart';

class BloodNestApp extends ConsumerStatefulWidget {
  const BloodNestApp({super.key, this.theme});

  /// Overrides the default theme (tests use a bundled font instead of the
  /// Inter Google Font, which needs the network).
  final ThemeData? theme;

  @override
  ConsumerState<BloodNestApp> createState() => _BloodNestAppState();
}

class _BloodNestAppState extends ConsumerState<BloodNestApp> {
  @override
  void initState() {
    super.initState();
    final push = ref.read(pushServiceProvider);
    final router = ref.read(routerProvider);
    push.onOpenRequest = (id) {
      // Before sign-in finishes, park it; MainShell opens it once ready.
      if (ref.read(currentProfileProvider).value == null) {
        push.pendingRequestId = id;
      } else {
        router.push('/request/$id');
      }
    };
    push.init();

    // Register this device for pushes whenever someone signs in.
    ref.listenManual(currentUidProvider, (_, uid) {
      if (uid != null) push.registerUser(uid);
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: widget.theme ?? AppTheme.light(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
