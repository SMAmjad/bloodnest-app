import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/firebase_setup.dart';
import 'core/theme/app_theme.dart';

/// Runs in a separate isolate when a push arrives while the app is in the
/// background. Notification payloads are shown by the OS automatically.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) await initFirebase();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  try {
    await initFirebase();
  } catch (e) {
    runApp(_SetupRequiredApp(error: e));
    return;
  }

  FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);

  runApp(
    ProviderScope(
      // Firestore errors (offline, permissions) are surfaced in the UI with a
      // retry button instead of being retried silently forever.
      retry: (_, _) => null,
      child: const BloodNestApp(),
    ),
  );
}

class _SetupRequiredApp extends StatelessWidget {
  const _SetupRequiredApp({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    home: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/images/logo.png', height: 90),
              const SizedBox(height: 24),
              const Text(
                'Firebase is not configured',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Run `flutterfire configure` in the project folder, then '
                'restart the app.\n\n$error',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
