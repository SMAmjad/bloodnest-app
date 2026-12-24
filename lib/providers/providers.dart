import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/location_service.dart';
import '../core/services/push_notification_service.dart';
import '../data/activity_repositories.dart';
import '../data/auth_repository.dart';
import '../data/matching_service.dart';
import '../data/profile_repository.dart';
import '../data/request_repository.dart';
import '../models/blood_request.dart';
import '../models/enums.dart';
import '../models/misc_models.dart';
import '../models/user_profile.dart';

// ---------------------------------------------------------------- services --

final firestoreProvider = Provider<FirebaseFirestore>(
  (_) => FirebaseFirestore.instance,
);

final storageProvider = Provider<FirebaseStorage>(
  (_) => FirebaseStorage.instance,
);

final firebaseAuthProvider = Provider<FirebaseAuth>(
  (_) => FirebaseAuth.instance,
);

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
    ref.watch(storageProvider),
  ),
);
final profileRepositoryProvider = Provider(
  (ref) => ProfileRepository(
    ref.watch(firestoreProvider),
    ref.watch(storageProvider),
  ),
);
final requestRepositoryProvider = Provider(
  (ref) => RequestRepository(ref.watch(firestoreProvider)),
);
final donationRepositoryProvider = Provider(
  (ref) => DonationRepository(ref.watch(firestoreProvider)),
);
final notificationRepositoryProvider = Provider(
  (ref) => NotificationRepository(ref.watch(firestoreProvider)),
);
final matchingServiceProvider = Provider(
  (ref) => MatchingService(ref.watch(firestoreProvider)),
);
final locationServiceProvider = Provider((_) => LocationService());
final pushServiceProvider = Provider(
  (ref) => PushNotificationService(ref.watch(firestoreProvider)),
);

// ----------------------------------------------------------------- session --

final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

final currentUidProvider = Provider<String?>(
  (ref) => ref.watch(authStateProvider).value?.uid,
);

/// Whether the signed-in account uses email + password (Google / Apple
/// accounts have no password to change or confirm with).
final hasPasswordProvider = Provider<bool>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(authRepositoryProvider).hasPassword;
});

/// Profile of the signed-in user (null while signed out / not created yet).
final currentProfileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watch(uid);
});

final notificationsEnabledProvider = StreamProvider<bool>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(true);
  return ref.watch(profileRepositoryProvider).watchNotificationsEnabled(uid);
});

// ---------------------------------------------------------------- requests --

final requestProvider = StreamProvider.autoDispose
    .family<BloodRequest?, String>(
      (ref, id) => ref.watch(requestRepositoryProvider).watch(id),
    );

final myRequestsProvider = StreamProvider<List<BloodRequest>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(requestRepositoryProvider).watchMine(uid);
});

/// Active requests near the current user. Donors only see requests their
/// blood group can serve; hospitals and patients see everything nearby.
final nearbyRequestsProvider = StreamProvider<List<NearbyRequest>>((ref) {
  // Only re-subscribe when the fields that affect the query change, not on
  // every profile edit (e.g. toggling availability).
  final key = ref.watch(
    currentProfileProvider.select((p) {
      final v = p.value;
      return v == null ? null : (v.uid, v.role, v.bloodGroup, v.location);
    }),
  );
  if (key == null) return Stream.value(const []);
  final (uid, role, group, center) = key;
  if (center == null) return Stream.value(const []);

  return ref
      .watch(requestRepositoryProvider)
      .watchNearby(center)
      .map(
        (list) => list.where((n) {
          final r = n.request;
          if (r.patientId == uid) return false;
          if (role == UserRole.donor && group != null) {
            return group.canDonateTo(r.bloodGroup);
          }
          return true;
        }).toList(),
      );
});

// ---------------------------------------------------------------- matching --

final donorMatchesProvider = FutureProvider.autoDispose
    .family<List<MatchResult>, String>((ref, requestId) async {
      final request = await ref.watch(requestProvider(requestId).future);
      if (request == null) return const [];
      return ref.watch(matchingServiceProvider).donorsFor(request);
    });

final hospitalMatchesProvider = FutureProvider.autoDispose
    .family<List<MatchResult>, String>((ref, requestId) async {
      final request = await ref.watch(requestProvider(requestId).future);
      if (request == null) return const [];
      return ref.watch(matchingServiceProvider).hospitalsFor(request);
    });

final profileByIdProvider = FutureProvider.autoDispose
    .family<UserProfile?, String>(
      (ref, uid) => ref.watch(profileRepositoryProvider).fetch(uid),
    );

// ---------------------------------------------------------------- activity --

final myDonationsProvider = StreamProvider<List<Donation>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(donationRepositoryProvider).watchForDonor(uid);
});

final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(notificationRepositoryProvider).watch(uid);
});

final unreadCountProvider = StreamProvider<int>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(0);
  return ref.watch(notificationRepositoryProvider).watchUnreadCount(uid);
});
