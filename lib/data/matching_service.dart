import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';

import '../core/constants/app_constants.dart';
import '../models/blood_request.dart';
import '../models/enums.dart';
import '../models/misc_models.dart';
import '../models/user_profile.dart';

/// Smart matching: finds donors and hospitals within the match radius that
/// can actually help with a request and ranks them.
///
/// Score (0–100):
/// * proximity – up to 50 points (closer is better)
/// * already offered to help – 30 points
/// * exact blood group (keeps rare universal O- for those who need it) – 10
/// * hospitals: stock covering the full request – 10
class MatchingService {
  MatchingService(this._db);
  final FirebaseFirestore _db;

  GeoCollectionReference<Map<String, dynamic>> get _profiles =>
      GeoCollectionReference(_db.collection(Collections.profiles));

  Future<List<GeoDocumentSnapshot<Map<String, dynamic>>>> _nearby(
    GeoPoint center,
    UserRole role,
  ) => _profiles.fetchWithinWithDistance(
    center: GeoFirePoint(center),
    radiusInKm: AppConstants.matchRadiusKm,
    field: 'geo',
    geopointFrom: (d) => (d['geo'] as Map)['geopoint'] as GeoPoint,
    strictMode: true,
    queryBuilder: (q) => q.where('role', isEqualTo: role.name),
  );

  double _proximity(double km) =>
      50 * (1 - (km / AppConstants.matchRadiusKm)).clamp(0.0, 1.0);

  Future<List<MatchResult>> donorsFor(BloodRequest request) async {
    final snaps = await _nearby(request.location, UserRole.donor);
    final compatible = request.bloodGroup.canReceiveFrom;

    final results = <MatchResult>[];
    for (final snap in snaps) {
      final donor = UserProfile.fromDoc(snap.documentSnapshot);
      final group = donor.bloodGroup;
      if (donor.uid == request.patientId || group == null) continue;
      if (!compatible.contains(group)) continue;

      final responded = request.responderIds.contains(donor.uid);
      // Someone who already offered stays visible even if they toggled off.
      if (!responded && (!donor.isAvailable || !donor.isEligibleToDonate)) {
        continue;
      }

      final km = snap.distanceFromCenterInKm;
      final score =
          _proximity(km) +
          (responded ? 30 : 0) +
          (group == request.bloodGroup ? 10 : 0) +
          10; // eligible & available
      results.add(
        MatchResult(
          profile: donor,
          distanceKm: km,
          score: score,
          hasResponded: responded,
        ),
      );
    }
    results.sort((a, b) => b.score.compareTo(a.score));
    return results;
  }

  Future<List<MatchResult>> hospitalsFor(BloodRequest request) async {
    final snaps = await _nearby(request.location, UserRole.hospital);

    final results = <MatchResult>[];
    for (final snap in snaps) {
      final hospital = UserProfile.fromDoc(snap.documentSnapshot);
      final units = hospital.compatibleStockFor(request.bloodGroup);
      final responded = request.responderIds.contains(hospital.uid);
      if (units <= 0 && !responded) continue;

      final km = snap.distanceFromCenterInKm;
      final exact = (hospital.inventory[request.bloodGroup] ?? 0) > 0;
      final score =
          _proximity(km) +
          (responded ? 30 : 0) +
          (exact ? 10 : 0) +
          (units >= request.units ? 10 : 0);
      results.add(
        MatchResult(
          profile: hospital,
          distanceKm: km,
          score: score,
          hasResponded: responded,
          compatibleUnits: units,
        ),
      );
    }
    results.sort((a, b) => b.score.compareTo(a.score));
    return results;
  }
}
