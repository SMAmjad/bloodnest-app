import 'dart:io';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';

import '../core/constants/app_constants.dart';
import '../models/blood_group.dart';
import '../models/enums.dart';
import '../models/user_profile.dart';

class ProfileRepository {
  ProfileRepository(this._db, this._storage);
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  /// Storage path of a user's profile picture.
  static String photoPath(String uid) => 'profile_photos/$uid.jpg';

  /// Uploads a (cropped) JPEG as the user's profile picture.
  Future<void> uploadPhoto(String uid, File jpeg) async {
    final ref = _storage.ref(photoPath(uid));
    await ref.putFile(
      jpeg,
      SettableMetadata(
        contentType: 'image/jpeg',
        cacheControl: 'public, max-age=86400',
      ),
    );
    final url = await ref.getDownloadURL();
    // Version param so every device shows the new picture immediately.
    final versioned = Uri.parse(url)
        .replace(
          queryParameters: {
            ...Uri.parse(url).queryParameters,
            'v': '${DateTime.now().millisecondsSinceEpoch}',
          },
        )
        .toString();
    await _profiles.doc(uid).update({
      'photoUrl': versioned,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Downloads the current stored picture (to re-crop it).
  Future<File?> downloadPhoto(String uid, String targetPath) async {
    try {
      final bytes = await _storage.ref(photoPath(uid)).getData(10 << 20);
      if (bytes == null) return null;
      return File(targetPath)..writeAsBytesSync(bytes);
    } on FirebaseException {
      return null;
    }
  }

  Future<void> removePhoto(String uid) async {
    try {
      await _storage.ref(photoPath(uid)).delete();
    } on FirebaseException catch (e) {
      // Google / Apple photos aren't in our storage.
      if (e.code != 'object-not-found') rethrow;
    }
    await _profiles.doc(uid).update({
      'photoUrl': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  CollectionReference<Map<String, dynamic>> get _profiles =>
      _db.collection(Collections.profiles);
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection(Collections.users);

  /// Geo field (`{geopoint, geohash}`) used by radius queries. Donor points are
  /// rounded so their exact home address is never exposed to other users.
  static Map<String, dynamic> geoFor(GeoPoint point, UserRole role) {
    final p = role == UserRole.donor ? _round(point) : point;
    return GeoFirePoint(p).data;
  }

  static GeoPoint _round(GeoPoint p) {
    final f = math.pow(10, AppConstants.publicLocationDecimals);
    return GeoPoint(
      (p.latitude * f).roundToDouble() / f,
      (p.longitude * f).roundToDouble() / f,
    );
  }

  Stream<UserProfile?> watch(String uid) => _profiles
      .doc(uid)
      .snapshots()
      .map((d) => d.exists ? UserProfile.fromDoc(d) : null);

  Future<UserProfile?> fetch(String uid) async {
    final d = await _profiles.doc(uid).get();
    return d.exists ? UserProfile.fromDoc(d) : null;
  }

  Stream<bool> watchNotificationsEnabled(String uid) => _users
      .doc(uid)
      .snapshots()
      .map((d) => (d.data()?['notificationsEnabled'] as bool?) ?? true);

  Future<void> setNotificationsEnabled(String uid, bool enabled) =>
      _users.doc(uid).set({
        'notificationsEnabled': enabled,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> update(
    String uid, {
    String? name,
    String? phone,
    String? address,
    BloodGroup? bloodGroup,
    Gender? gender,
    String? hospitalName,
  }) => _profiles.doc(uid).update({
    'name': ?name?.trim(),
    'phone': ?phone?.trim(),
    'address': ?address?.trim(),
    'bloodGroup': ?bloodGroup?.label,
    'gender': ?gender?.name,
    'hospitalName': ?hospitalName?.trim(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> updateLocation(
    String uid,
    UserRole role,
    GeoPoint point, {
    String? address,
  }) => _profiles.doc(uid).update({
    'geo': geoFor(point, role),
    if (address != null && address.isNotEmpty) 'address': address,
    'locationUpdatedAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> setAvailability(String uid, bool available) =>
      _profiles.doc(uid).update({
        'isAvailable': available,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> updateInventory(String uid, Map<BloodGroup, int> inventory) =>
      _profiles.doc(uid).update({
        'inventory': {
          for (final g in BloodGroup.values) g.label: inventory[g] ?? 0,
        },
        'inventoryUpdatedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
