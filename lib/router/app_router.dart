import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/auth_screen.dart';
import '../features/auth/complete_profile_screen.dart';
import '../features/contact/contact_screen.dart';
import '../features/donor/record_donation_screen.dart';
import '../features/help/help_screen.dart';
import '../features/home/home_screen.dart';
import '../features/legal/legal_screen.dart';
import '../features/hospital/inventory_screen.dart';
import '../features/location/location_picker_screen.dart';
import '../features/matching/map_view_screen.dart';
import '../features/matching/match_results_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/profile/edit_profile_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/requests/post_request_screen.dart';
import '../features/requests/request_details_screen.dart';
import '../features/requests/requests_screen.dart';
import '../features/settings/change_password_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/main_shell.dart';
import '../features/splash/splash_screen.dart';
import '../models/misc_models.dart';
import '../providers/providers.dart';

final _rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects whenever the session or profile changes.
  final refresh = ValueNotifier<int>(0);
  void bump() => refresh.value++;
  final creating = ref.read(authRepositoryProvider).creatingAccount
    ..addListener(bump);
  ref
    ..listen(authStateProvider, (_, _) => bump())
    ..listen(currentProfileProvider, (_, _) => bump())
    ..onDispose(() {
      creating.removeListener(bump);
      refresh.dispose();
    });

  const entryRoutes = {'/splash', '/auth', '/complete-profile'};

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final auth = ref.read(authStateProvider);
      if (!auth.hasValue) return loc == '/splash' ? null : '/splash';
      // Terms / Privacy are readable signed in or out.
      if (loc.startsWith('/legal/')) return null;

      if (auth.value == null) return loc == '/auth' ? null : '/auth';

      final profile = ref.read(currentProfileProvider);
      // Still loading (or reloading for a newly signed-in user).
      if (profile.isLoading || !profile.hasValue) {
        if (loc == '/auth' || loc == '/complete-profile') return null;
        return loc == '/splash' ? null : '/splash';
      }
      if (profile.value == null) {
        // Email sign-up writes the profile itself; stay put meanwhile.
        if (creating.value && loc == '/auth') return null;
        // Google / Apple first sign-in: collect the missing details.
        return loc == '/complete-profile' ? null : '/complete-profile';
      }
      if (entryRoutes.contains(loc)) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/auth', builder: (_, _) => const AuthScreen()),
      GoRoute(
        path: '/complete-profile',
        builder: (_, _) => const CompleteProfileScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/requests',
                builder: (_, _) => const RequestsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/new-request',
        builder: (_, _) => const PostRequestScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/request/:id',
        builder: (_, s) => RequestDetailsScreen(id: s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'matches',
            builder: (_, s) => MatchResultsScreen(
              requestId: s.pathParameters['id']!,
              initialTab: s.uri.queryParameters['tab'] == 'hospitals' ? 1 : 0,
            ),
          ),
          GoRoute(
            path: 'map',
            builder: (_, s) =>
                MapViewScreen(requestId: s.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/contact/:uid',
        builder: (_, s) => ContactScreen(
          uid: s.pathParameters['uid']!,
          match: s.extra is MatchResult ? s.extra! as MatchResult : null,
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/settings',
        builder: (_, _) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'password',
            builder: (_, _) => const ChangePasswordScreen(),
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/help',
        builder: (_, _) => const HelpScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/legal/:doc',
        builder: (_, s) =>
            LegalScreen(doc: LegalDoc.fromSlug(s.pathParameters['doc'])),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/edit-profile',
        builder: (_, _) => const EditProfileScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/inventory',
        builder: (_, _) => const InventoryScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/record-donation',
        builder: (_, _) => const RecordDonationScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/pick-location',
        builder: (_, s) => LocationPickerScreen(
          initial: s.extra is PickedLocation
              ? s.extra! as PickedLocation
              : null,
        ),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
