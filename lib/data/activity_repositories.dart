import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_constants.dart';
import '../models/misc_models.dart';

class DonationRepository {
  DonationRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(Collections.donations);

  Stream<List<Donation>> watchForDonor(String uid) => _col
      .where('donorId', isEqualTo: uid)
      .orderBy('date', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(Donation.fromDoc).toList());

  /// Records a donation the donor made (e.g. at a blood bank) and updates
  /// their eligibility date.
  Future<void> record({
    required String donorId,
    required DateTime date,
    required DateTime? currentLastDonation,
    String place = '',
  }) async {
    final batch = _db.batch()
      ..set(_col.doc(), {
        'donorId': donorId,
        'date': Timestamp.fromDate(date),
        'place': place.trim(),
        'units': 1,
        'source': 'manual',
        'createdAt': FieldValue.serverTimestamp(),
      });
    final isLatest =
        currentLastDonation == null || date.isAfter(currentLastDonation);
    batch.update(_db.collection(Collections.profiles).doc(donorId), {
      'donationCount': FieldValue.increment(1),
      if (isLatest) 'lastDonationAt': Timestamp.fromDate(date),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }
}

class NotificationRepository {
  NotificationRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _col(String uid) => _db
      .collection(Collections.users)
      .doc(uid)
      .collection(Collections.notifications);

  Stream<List<AppNotification>> watch(String uid) =>
      _col(uid)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots()
          .map((s) => s.docs.map(AppNotification.fromDoc).toList());

  Stream<int> watchUnreadCount(String uid) =>
      _col(uid)
          .where('read', isEqualTo: false)
          .limit(99)
          .snapshots()
          .map((s) => s.size);

  Future<void> markRead(String uid, String id) =>
      _col(uid).doc(id).update({'read': true});

  Future<void> markAllRead(String uid) async {
    final unread = await _col(uid).where('read', isEqualTo: false).get();
    if (unread.docs.isEmpty) return;
    final batch = _db.batch();
    for (final d in unread.docs) {
      batch.update(d.reference, {'read': true});
    }
    await batch.commit();
  }
}
