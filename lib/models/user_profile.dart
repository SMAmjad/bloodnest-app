import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_constants.dart';
import 'blood_group.dart';
import 'enums.dart';

/// Public profile stored in `profiles/{uid}`. Readable by every signed-in user
/// so that matching works, which is why it holds no email, tokens or exact
/// donor coordinates.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.role,
    required this.phone,
    this.bloodGroup,
    this.gender,
    this.hospitalName,
    this.address = '',
    this.location,
    this.isAvailable = true,
    this.lastDonationAt,
    this.donationCount = 0,
    this.inventory = const {},
    this.photoUrl,
    this.createdAt,
  });

  final String uid;
  final String name;
  final UserRole role;
  final String phone;
  final BloodGroup? bloodGroup;
  final Gender? gender;
  final String? hospitalName;
  final String address;
  final GeoPoint? location;
  final bool isAvailable;
  final DateTime? lastDonationAt;
  final int donationCount;

  /// Hospital blood stock: units available per group.
  final Map<BloodGroup, int> inventory;

  /// Profile picture (Firebase Storage or the Google/Apple account photo).
  final String? photoUrl;
  final DateTime? createdAt;

  bool get isDonor => role == UserRole.donor;
  bool get isHospital => role == UserRole.hospital;
  bool get isPatient => role == UserRole.patient;

  String get displayName =>
      isHospital && (hospitalName?.isNotEmpty ?? false) ? hospitalName! : name;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    final first = parts.first[0];
    final second = parts.length > 1 ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }

  DateTime? get nextEligibleDate => lastDonationAt?.add(
    const Duration(days: AppConstants.donationIntervalDays),
  );

  bool get isEligibleToDonate {
    final next = nextEligibleDate;
    return next == null || !DateTime.now().isBefore(next);
  }

  int get totalStock => inventory.values.fold(0, (total, n) => total + n);

  /// Units of blood this hospital holds that a [recipient] can receive.
  int compatibleStockFor(BloodGroup recipient) => recipient.canReceiveFrom.fold(
    0,
    (total, group) => total + (inventory[group] ?? 0),
  );

  factory UserProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final geo = d['geo'];
    final rawInventory = d['inventory'];
    return UserProfile(
      uid: doc.id,
      name: (d['name'] as String?) ?? '',
      role: UserRole.parse(d['role']),
      phone: (d['phone'] as String?) ?? '',
      bloodGroup: BloodGroup.tryParse(d['bloodGroup']),
      gender: Gender.tryParse(d['gender']),
      hospitalName: d['hospitalName'] as String?,
      address: (d['address'] as String?) ?? '',
      location: geo is Map ? geo['geopoint'] as GeoPoint? : null,
      isAvailable: (d['isAvailable'] as bool?) ?? true,
      lastDonationAt: (d['lastDonationAt'] as Timestamp?)?.toDate(),
      donationCount: (d['donationCount'] as num?)?.toInt() ?? 0,
      inventory: {
        if (rawInventory is Map)
          for (final e in rawInventory.entries)
            ?BloodGroup.tryParse(e.key): (e.value as num?)?.toInt() ?? 0,
      },
      photoUrl: d['photoUrl'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
