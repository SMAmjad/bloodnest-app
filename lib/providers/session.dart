import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Signs out after detaching this device from push notifications.
Future<void> signOutUser(WidgetRef ref) async {
  await ref.read(pushServiceProvider).unregisterUser();
  await ref.read(authRepositoryProvider).signOut();
}
