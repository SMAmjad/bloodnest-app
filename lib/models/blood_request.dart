import 'package:cloud_firestore/cloud_firestore.dart';

import 'blood_group.dart';
import 'enums.dart';

/// A request for blood stored in `blood_requests/{id}`.
class BloodRequest {
  const BloodRequest({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.patientPhone,
    required this.bloodGroup,
    required this.units,
    required this.urgency,
    required this.status,
    required this.address,
    required this.location,
    this.message = '',
    this.responderIds = const [],
    this.fulfilledBy,
    this.createdAt,
  });

  final String id;
  final String patientId;
  final String patientName;
  final String patientPhone;
  final BloodGroup bloodGroup;
  final int units;
  final Urgency urgency;
  final RequestStatus status;
  final String address;
  final GeoPoint location;
  final String message;

  /// Donors / hospitals who tapped "I can help".
  final List<String> responderIds;

  /// The responder the patient confirmed actually donated.
  final String? fulfilledBy;
  final DateTime? createdAt;

  factory BloodRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final geo = d['geo'] as Map?;
    return BloodRequest(
      id: doc.id,
      patientId: d['patientId'] as String? ?? '',
      patientName: d['patientName'] as String? ?? '',
      patientPhone: d['patientPhone'] as String? ?? '',
      bloodGroup: BloodGroup.tryParse(d['bloodGroup']) ?? BloodGroup.oPos,
      units: (d['units'] as num?)?.toInt() ?? 1,
      urgency: Urgency.parse(d['urgency']),
      status: RequestStatus.parse(d['status']),
      address: d['address'] as String? ?? '',
      location: geo?['geopoint'] as GeoPoint? ?? const GeoPoint(0, 0),
      message: d['message'] as String? ?? '',
      responderIds: List<String>.from(d['responderIds'] as List? ?? const []),
      fulfilledBy: d['fulfilledBy'] as String?,
      // Pending server timestamps are null locally until the write lands.
      createdAt:
          (d['createdAt'] as Timestamp?)?.toDate() ??
          (doc.metadata.hasPendingWrites ? DateTime.now() : null),
    );
  }
}
