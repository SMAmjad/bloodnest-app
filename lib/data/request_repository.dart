import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';

import '../core/constants/app_constants.dart';
import '../models/blood_group.dart';
import '../models/blood_request.dart';
import '../models/enums.dart';
import '../models/misc_models.dart';
import '../models/user_profile.dart';

class RequestRepository {
  RequestRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(Collections.requests);

  Future<String> create({
    required UserProfile patient,
    required BloodGroup bloodGroup,
    required int units,
    required Urgency urgency,
    required GeoPoint location,
    required String address,
    String message = '',
  }) async {
    final ref = await _col.add({
      'patientId': patient.uid,
      'patientName': patient.displayName,
      'patientPhone': patient.phone,
      'bloodGroup': bloodGroup.label,
      'units': units,
      'urgency': urgency.name,
      'status': RequestStatus.pending.name,
      'address': address.trim(),
      'message': message.trim(),
      'geo': GeoFirePoint(location).data,
      'responderIds': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Stream<BloodRequest?> watch(String id) => _col
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? BloodRequest.fromDoc(d) : null);

  Stream<List<BloodRequest>> watchMine(String uid) => _col
      .where('patientId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(BloodRequest.fromDoc).toList());

  /// Active requests within [radiusKm] of [center], nearest first.
  Stream<List<NearbyRequest>> watchNearby(
    GeoPoint center, {
    double radiusKm = AppConstants.matchRadiusKm,
  }) {
    return GeoCollectionReference<Map<String, dynamic>>(_col)
        .subscribeWithinWithDistance(
          center: GeoFirePoint(center),
          radiusInKm: radiusKm,
          field: 'geo',
          geopointFrom: (d) => (d['geo'] as Map)['geopoint'] as GeoPoint,
          strictMode: true,
          queryBuilder: (q) => q.where(
            'status',
            whereIn: [RequestStatus.pending.name, RequestStatus.matched.name],
          ),
        )
        .map(
          (snaps) =>
              snaps
                  .map(
                    (s) => NearbyRequest(
                      BloodRequest.fromDoc(s.documentSnapshot),
                      s.distanceFromCenterInKm,
                    ),
                  )
                  .toList()
                ..sort((a, b) {
                  // Most urgent first, then nearest.
                  final u = b.request.urgency.index.compareTo(
                    a.request.urgency.index,
                  );
                  return u != 0 ? u : a.distanceKm.compareTo(b.distanceKm);
                }),
        );
  }

  /// A donor/hospital offers to help with a request.
  Future<void> respond(String id, String uid) => _col.doc(id).update({
    'responderIds': FieldValue.arrayUnion([uid]),
    'status': RequestStatus.matched.name,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> cancel(String id) => _col.doc(id).update({
    'status': RequestStatus.cancelled.name,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  /// Marks the request fulfilled. [donorId] (optional) gets the donation
  /// credited by a Cloud Function.
  Future<void> complete(String id, {String? donorId}) => _col.doc(id).update({
    'status': RequestStatus.completed.name,
    'fulfilledBy': ?donorId,
    'updatedAt': FieldValue.serverTimestamp(),
  });
}
