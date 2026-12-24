import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/constants/app_constants.dart';
import '../models/blood_group.dart';
import '../models/enums.dart';
import 'profile_repository.dart';

/// User-facing error with a readable message.
class AppException implements Exception {
  const AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Details collected at sign-up (email) or on "Complete your profile"
/// (Google / Apple). [email] and [password] are only used for email sign-up.
class SignUpData {
  const SignUpData({
    required this.name,
    required this.phone,
    required this.role,
    required this.address,
    this.email = '',
    this.password = '',
    this.bloodGroup,
    this.gender,
    this.hospitalName,
    this.location,
    this.photoUrl,
  });

  final String name;
  final String email;
  final String password;
  final String phone;
  final UserRole role;
  final String address;
  final BloodGroup? bloodGroup;
  final Gender? gender;
  final String? hospitalName;
  final GeoPoint? location;
  final String? photoUrl;
}

enum SocialProvider { google, apple }

class AuthRepository {
  AuthRepository(this._auth, this._db, this._storage);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// True when the account can sign in with a password (so password change
  /// and password re-authentication make sense).
  bool get hasPassword =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'password') ??
      false;

  // ------------------------------------------------------------ email ----

  Future<void> signIn(String email, String password) => _guard(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  /// True while an email account is being created, so the router doesn't
  /// briefly show "Complete your profile" before the profile is written.
  final creatingAccount = ValueNotifier<bool>(false);

  Future<void> signUp(SignUpData data) => _guard(() async {
    creatingAccount.value = true;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: data.email.trim(),
        password: data.password,
      );
      final user = credential.user!;
      try {
        await user.updateDisplayName(data.name.trim());
        await _writeProfile(user, data);
      } catch (e) {
        // Don't leave an auth account without a profile behind.
        await user.delete().catchError((_) {});
        rethrow;
      }
    } finally {
      creatingAccount.value = false;
    }
  });

  // ----------------------------------------------------------- social ----

  static bool _googleReady = false;

  /// Signs in with Google or Apple. Returns false if the user cancelled.
  /// New users then land on "Complete your profile".
  Future<bool> signInWith(SocialProvider provider) => _guard(() async {
    switch (provider) {
      case SocialProvider.google:
        final credential = await _googleCredential();
        if (credential == null) return false;
        await _auth.signInWithCredential(credential);
      case SocialProvider.apple:
        try {
          await _auth.signInWithProvider(_appleProvider());
        } on FirebaseAuthException catch (e) {
          if (e.code == 'canceled' || e.code == 'web-context-canceled') {
            return false;
          }
          rethrow;
        }
    }
    return true;
  });

  Future<AuthCredential?> _googleCredential() async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize();
      _googleReady = true;
    }
    try {
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw const AppException('Google sign-in failed.');
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw AppException(
        'Google sign-in failed (${e.code.name}). Please try again.',
      );
    }
  }

  AppleAuthProvider _appleProvider() => AppleAuthProvider()
    ..addScope('email')
    ..addScope('name');

  /// Creates the profile for a signed-in user who has none yet
  /// (first Google / Apple sign-in).
  Future<void> completeProfile(SignUpData data) => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) throw const AppException('Please sign in again.');
    if (data.name.trim().isNotEmpty && user.displayName != data.name.trim()) {
      await user.updateDisplayName(data.name.trim());
    }
    await _writeProfile(user, data);
  });

  Future<void> _writeProfile(User user, SignUpData data) async {
    final batch = _db.batch()
      // Merge: the push service may already have saved this device's token.
      ..set(_db.collection(Collections.users).doc(user.uid), {
        'email': user.email ?? data.email.trim(),
        'notificationsEnabled': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true))
      ..set(_db.collection(Collections.profiles).doc(user.uid), {
        'name': data.name.trim(),
        'role': data.role.name,
        'phone': data.phone.trim(),
        'address': data.address.trim(),
        if (data.photoUrl != null) 'photoUrl': data.photoUrl,
        if (data.bloodGroup != null) 'bloodGroup': data.bloodGroup!.label,
        if (data.gender != null) 'gender': data.gender!.name,
        if (data.role == UserRole.hospital)
          'hospitalName': data.hospitalName?.trim(),
        if (data.role == UserRole.hospital)
          'inventory': {for (final g in BloodGroup.values) g.label: 0},
        if (data.role == UserRole.donor) ...{
          'isAvailable': true,
          'donationCount': 0,
        },
        if (data.location != null)
          'geo': ProfileRepository.geoFor(data.location!, data.role),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    await batch.commit();
  }

  // ---------------------------------------------------------- account ----

  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  Future<void> changePassword(String current, String next) => _guard(() async {
    final user = await _reauthenticate(current);
    await user.updatePassword(next);
  });

  /// Permanently deletes the account and personal data (Play Store policy).
  /// [password] is only needed for email accounts; Google / Apple users
  /// confirm with their provider instead.
  Future<void> deleteAccount({String? password}) => _guard(() async {
    final user = await _reauthenticate(password);
    final uid = user.uid;

    final active = await _db
        .collection(Collections.requests)
        .where('patientId', isEqualTo: uid)
        .where('status', whereIn: ['pending', 'matched'])
        .get();
    final batch = _db.batch();
    for (final doc in active.docs) {
      batch.update(doc.reference, {
        'status': RequestStatus.cancelled.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();

    // Firestore does not delete sub-collections with their parent, so the
    // notifications and donation history are removed explicitly.
    final userDoc = _db.collection(Collections.users).doc(uid);
    await _deleteAll(userDoc.collection(Collections.notifications));
    await _deleteAll(
      _db.collection(Collections.donations).where('donorId', isEqualTo: uid),
    );
    await (_db.batch()
          ..delete(_db.collection(Collections.profiles).doc(uid))
          ..delete(userDoc))
        .commit();
    await _storage
        .ref(ProfileRepository.photoPath(uid))
        .delete()
        .catchError((_) {});
    await user.delete();
    await _signOutGoogle();
  });

  /// Deletes every document matched by [query], in batches.
  Future<void> _deleteAll(Query<Map<String, dynamic>> query) async {
    while (true) {
      final page = await query.limit(400).get();
      if (page.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      if (page.docs.length < 400) return;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    await _signOutGoogle();
  }

  Future<void> _signOutGoogle() async {
    if (!_googleReady) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      debugPrint('Google sign-out: $e');
    }
  }

  Future<User> _reauthenticate(String? password) async {
    final user = _auth.currentUser;
    if (user == null) throw const AppException('Please sign in again.');
    final providers = user.providerData.map((p) => p.providerId).toSet();

    if (providers.contains('password') && password != null) {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
    } else if (providers.contains('google.com')) {
      final credential = await _googleCredential();
      if (credential == null) throw const AppException('Cancelled.');
      await user.reauthenticateWithCredential(credential);
    } else if (providers.contains('apple.com')) {
      await user.reauthenticateWithProvider(_appleProvider());
    } else {
      throw const AppException('Please enter your password.');
    }
    return user;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e.code));
    } on FirebaseException catch (e) {
      throw AppException(e.message ?? 'Something went wrong. Please retry.');
    }
  }

  static String _authMessage(String code) => switch (code) {
    'invalid-email' => 'That email address looks invalid.',
    'user-disabled' => 'This account has been disabled.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => 'Incorrect email or password.',
    'email-already-in-use' => 'An account already exists with this email.',
    'account-exists-with-different-credential' =>
      'This email is already registered with another sign-in method. '
          'Log in with that method instead.',
    'weak-password' => 'Please choose a stronger password (min 6 characters).',
    'too-many-requests' => 'Too many attempts. Please wait and try again.',
    'network-request-failed' => 'No internet connection.',
    'requires-recent-login' => 'Please sign in again to continue.',
    'operation-not-allowed' =>
      'This sign-in method isn\'t enabled yet. Please use email for now.',
    _ => 'Something went wrong ($code). Please try again.',
  };
}
