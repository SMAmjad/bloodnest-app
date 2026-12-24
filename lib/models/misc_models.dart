import 'package:cloud_firestore/cloud_firestore.dart';

import 'blood_request.dart';
import 'user_profile.dart';

/// A completed donation in `donations/{id}`.
class Donation {
  const Donation({
    required this.id,
    required this.donorId,
    required this.date,
    this.requestId,
    this.place = '',
    this.units = 1,
  });

  final String id;
  final String donorId;
  final DateTime date;
  final String? requestId;
  final String place;
  final int units;

  factory Donation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Donation(
      id: doc.id,
      donorId: d['donorId'] as String? ?? '',
      date: (d['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      requestId: d['requestId'] as String?,
      place: d['place'] as String? ?? '',
      units: (d['units'] as num?)?.toInt() ?? 1,
    );
  }
}

/// In-app notification in `users/{uid}/notifications/{id}` (written by
/// Cloud Functions alongside the push message).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.read,
    this.type = '',
    this.requestId,
    this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final bool read;
  final String type;
  final String? requestId;
  final DateTime? createdAt;

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return AppNotification(
      id: doc.id,
      title: d['title'] as String? ?? '',
      body: d['body'] as String? ?? '',
      read: d['read'] as bool? ?? false,
      type: d['type'] as String? ?? '',
      requestId: d['requestId'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// A donor or hospital ranked against a request.
class MatchResult {
  const MatchResult({
    required this.profile,
    required this.distanceKm,
    required this.score,
    this.hasResponded = false,
    this.compatibleUnits = 0,
  });

  final UserProfile profile;
  final double distanceKm;

  /// 0–100. Higher is a better match.
  final double score;
  final bool hasResponded;

  /// Hospitals only: units of compatible blood in stock.
  final int compatibleUnits;
}

/// A nearby request together with its distance from the viewer.
class NearbyRequest {
  const NearbyRequest(this.request, this.distanceKm);
  final BloodRequest request;
  final double distanceKm;
}
