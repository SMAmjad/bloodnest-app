// The full user journey on the host machine (no phone or Android emulator).
// The real app (router, screens, repositories, matching, geo queries) runs
// against in-memory Firebase fakes. Cloud Functions don't run here: the
// documents they write are added by `_Functions` below in the same shape as
// functions/src/index.ts. The functions themselves are tested against the
// Firebase emulators in functions/test (npm run test:emulator).
//
//   flutter test test/app_flow_test.dart
import 'dart:io';

import 'package:bloodnest/app.dart';
import 'package:bloodnest/core/services/location_service.dart';
import 'package:bloodnest/core/services/push_notification_service.dart';
import 'package:bloodnest/core/theme/app_theme.dart';
import 'package:bloodnest/data/profile_repository.dart';
import 'package:bloodnest/features/profile/profile_photo.dart';
import 'package:bloodnest/providers/providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:flutter/services.dart' show PlatformViewCreatedCallback;
import 'package:material_ui/material_ui.dart';

import '../test_preview/screens_preview_test.dart' show loadFonts;

const password = 'Passw0rd!';
const clifton = GeoPoint(24.8138, 67.0300);

void main() {
  setUpAll(() async {
    await loadFonts();
    // Native map views can't render on the host: show a plain placeholder.
    GoogleMapsFlutterPlatform.instance = _FakeMaps();
  });

  testWidgets('donor and patient complete a blood request end to end', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => t.binding.setSurfaceSize(null));

    final db = FakeFirebaseFirestore();
    final auth = _MultiUserAuth();
    final storage = MockFirebaseStorage();
    final functions = _Functions(db);

    await t.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          firestoreProvider.overrideWithValue(db),
          firebaseAuthProvider.overrideWithValue(auth),
          storageProvider.overrideWithValue(storage),
          locationServiceProvider.overrideWithValue(_FakeLocation()),
          pushServiceProvider.overrideWithValue(_FakePush(db)),
        ],
        child: BloodNestApp(theme: AppTheme.light(fontFamily: 'Roboto')),
      ),
    );
    await t.waitFor(
      find.text('Login or create an account\nto find and donate blood'),
    );

    // 1. Donor signs up.
    await t.signUp(
      name: 'Ayesha Khan',
      email: 'donor@test.com',
      role: 'Donor',
      phone: '03211234567',
    );
    await t.waitFor(find.text("DONOR'S DASHBOARD"));
    await t.shot('flow_01_donor_dashboard');
    await t.logout();

    // 2. Patient signs up and posts a request.
    await t.signUp(
      name: 'Hassan Ali',
      email: 'patient@test.com',
      role: 'Patient',
      phone: '03001234567',
    );
    await t.waitFor(find.text("PATIENT'S DASHBOARD"));
    await t.tapOn(find.text('Post Emergency Blood Request'));
    await t.waitFor(find.text('Post Blood Request'));
    await t.waitGone(find.text('Where is the blood needed?'));
    await t.shot('flow_02_post_request');
    await t.tapOn(find.text('SUBMIT'));
    await t.waitFor(find.text('Request Details'));
    await t.waitFor(find.text('Pending'));
    await t.shot('flow_03_request_details');

    // Request is stored with a geohash, so the geo queries below can find it.
    final requests = await db.collection('blood_requests').get();
    expect(requests.size, 1);
    final request = requests.docs.single;
    expect(request['status'], 'pending');
    expect((request['geo'] as Map)['geohash'], isA<String>());

    // Back on the dashboard: the request card is listed.
    await t.back();
    await t.waitFor(find.textContaining('A+ blood, 1 unit'));

    // Smart match (app-side 15 km geo query) lists the donor.
    await t.tapOn(find.text('View Matched Donors / Hospitals'));
    await t.waitFor(find.text('Smart Match Results'));
    await t.waitFor(find.text('Ayesha Khan'));
    await t.shot('flow_04_smart_match');
    await t.back();

    // onRequestCreated: alert the donor, confirm to the patient.
    await functions.onRequestCreated(request.id, donorEmail: 'donor@test.com');
    await t.tapOn(find.byTooltip('Notifications'));
    await t.waitFor(find.text('Request successfully posted'));
    await t.waitFor(find.textContaining('We alerted 1 donor(s)'));
    await t.shot('flow_05_patient_notifications');
    await t.back();
    await t.logout();

    // 3. Donor sees the alert + nearby request and offers help.
    await t.login('donor@test.com');
    await t.waitFor(find.text("DONOR'S DASHBOARD"));
    await t.tapOn(find.byTooltip('Notifications'));
    await t.waitFor(find.textContaining('A+ blood needed'));
    await t.back();
    await t.tapOn(find.textContaining('View Emergency Requests Nearby'));
    await t.waitFor(find.text('1 unit needed'));
    await t.shot('flow_06_nearby_requests');
    await t.tapOn(find.text('1 unit needed'));
    await t.waitFor(find.text('I can help'));
    await t.tapOn(find.text('I can help'));
    await t.tapOn(find.text('Yes, I can help'));
    await t.waitFor(find.textContaining('You offered to help'));
    await t.shot('flow_07_offered_help');
    await t.back();
    await t.logout();

    final afterOffer = await request.reference.get();
    expect(afterOffer['status'], 'matched');
    expect(afterOffer['responderIds'], [auth.uidOf('donor@test.com')]);
    await functions.onResponder(request.id, firstName: 'Ayesha');

    // 4. Patient is notified and confirms the donation.
    await t.login('patient@test.com');
    await t.waitFor(find.text("PATIENT'S DASHBOARD"));
    await t.waitFor(find.text('Matched'));
    await t.tapOn(find.byTooltip('Notifications'));
    await t.waitFor(find.text('Ayesha can help!'));
    await t.tapOn(find.text('Ayesha can help!'));
    await t.waitFor(find.text('Request Details'));
    await t.waitFor(find.textContaining('Offered to help (1)'));
    await t.scrollTo(find.text('I received the blood'));
    await t.tapOn(find.text('I received the blood'));
    await t.tapOn(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Ayesha Khan'),
      ),
    );
    await t.tapOn(find.text('Complete'));
    await t.waitFor(find.text('Completed'));
    await t.shot('flow_08_completed');
    await t.back();
    await t.back();
    await t.logout();

    final done = await request.reference.get();
    expect(done['status'], 'completed');
    expect(done['fulfilledBy'], auth.uidOf('donor@test.com'));
    await functions.onCompleted(request.id);

    // 5. Donor's history shows the credited donation.
    await t.login('donor@test.com');
    await t.waitFor(find.text("DONOR'S DASHBOARD"));
    await t.waitFor(find.text('Helped with 1 request'));
    await t.waitFor(find.textContaining('Eligible from'));
    await t.shot('flow_09_donor_history');
    await t.logout();

    // 6. First Google sign-in -> "Complete your profile" -> dashboard.
    auth.prepareGoogleUser(name: 'Zara Ahmed', email: 'zara@gmail.com');
    await t.runAsync(() => auth.signInWithCredential(null));
    await t.waitFor(find.text('Complete your profile'));
    expect(find.text('Zara Ahmed'), findsWidgets, reason: 'name prefilled');
    await t.type('Phone (e.g. 0300 1234567)', '03451234567');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump(const Duration(milliseconds: 400));
    await t.pick('Select Role', 'Patient');
    await t.pick('Blood Group', 'B+');
    await t.pick('Gender', 'Female');
    await t.useCurrentLocation();
    await t.shot('flow_10_complete_profile');
    await t.tapOn(find.widgetWithText(FilledButton, 'Continue'));
    await t.waitFor(find.text("PATIENT'S DASHBOARD"));
    await t.waitFor(find.text('Welcome, Zara'));
    // 7. Profile photo: upload shows it, "Remove photo" removes it.
    await t.tapOn(find.byIcon(Icons.person_outline_rounded));
    final uid = auth.currentUser!.uid;
    final photo = File('${Directory.systemTemp.path}/bn_avatar.jpg')
      ..writeAsBytesSync(List.filled(64, 7));
    await t.runAsync(
      () => ProfileRepository(db, storage).uploadPhoto(uid, photo),
    );
    final avatarImage = find.descendant(
      of: find.byType(EditableAvatar),
      matching: find.byType(Image),
    );
    await t.waitFor(avatarImage);
    expect(
      (await db.collection('profiles').doc(uid).get())['photoUrl'],
      isNotEmpty,
    );
    await t.tapOn(find.byType(EditableAvatar));
    await t.waitFor(find.text('Remove photo'));
    await t.shot('flow_11_photo_menu');
    await t.tapOn(find.text('Remove photo'));
    await t.tapOn(find.widgetWithText(FilledButton, 'Remove'));
    await t.waitGone(avatarImage);
    await t.waitFor(find.text('ZA'));
    expect(
      (await db.collection('profiles').doc(uid).get()).data()!.containsKey(
        'photoUrl',
      ),
      isFalse,
    );
  });
}

// ------------------------------------------------------------------ fakes --

/// MockFirebaseAuth keeps only the last created user; this remembers every
/// account by email so several people can sign in and out.
class _MultiUserAuth extends MockFirebaseAuth {
  _MultiUserAuth() : super(signedIn: false);

  final _users = <String, MockUser>{};

  String uidOf(String email) => _users[email]!.uid;

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (_users.containsKey(email)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    final cred = await super.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    _users[email] = cred.user! as MockUser;
    return cred;
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    final user = _users[email.trim()];
    if (user == null) throw FirebaseAuthException(code: 'user-not-found');
    mockUser = user;
    return super.signInWithEmailAndPassword(email: email, password: password);
  }

  /// The next signInWithCredential acts like a first Google sign-in.
  void prepareGoogleUser({required String name, required String email}) {
    final id = 'google-$email';
    final user = MockUser(
      uid: id,
      email: email,
      displayName: name,
      providerData: [
        UserInfo.fromPigeon(
          InternalUserInfo(
            uid: id,
            email: email,
            displayName: name,
            providerId: 'google.com',
            isAnonymous: false,
            isEmailVerified: true,
          ),
        ),
      ],
    );
    _users[email] = user;
    mockUser = user;
  }
}

class _FakeMaps extends MethodChannelGoogleMapsFlutter {
  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) => const ColoredBox(
    color: Color(0xFFE5E3DF),
    child: Center(child: Text('Map')),
  );
}

class _FakeLocation extends LocationService {
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<GeoPoint> currentLocation() async => clifton;
  @override
  Future<String> addressFor(GeoPoint point) async => 'Clifton, Karachi';
}

class _FakePush extends PushNotificationService {
  _FakePush(super.db);
  @override
  Future<void> init() async {}
  @override
  Future<void> registerUser(String uid) async {}
  @override
  Future<void> unregisterUser() async {}
}

/// Writes what the Cloud Functions write (see functions/src/index.ts).
class _Functions {
  _Functions(this.db);
  final FakeFirebaseFirestore db;

  Future<void> _notify(
    String uid,
    String title,
    String body,
    String type,
    String requestId,
  ) => db.collection('users').doc(uid).collection('notifications').add({
    'title': title,
    'body': body,
    'type': type,
    'requestId': requestId,
    'read': false,
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<Map<String, dynamic>> _request(String id) async =>
      (await db.collection('blood_requests').doc(id).get()).data()!;

  Future<void> onRequestCreated(String id, {required String donorEmail}) async {
    final r = await _request(id);
    final donors = await db
        .collection('profiles')
        .where('role', isEqualTo: 'donor')
        .get();
    for (final d in donors.docs) {
      await _notify(
        d.id,
        '${r['bloodGroup']} blood needed',
        '${r['units']} unit(s) needed. Can you help?',
        'new_request',
        id,
      );
    }
    await _notify(
      r['patientId'] as String,
      'Request successfully posted',
      'We alerted ${donors.size} donor(s) and 0 hospital(s) within 15 km.',
      'request_posted',
      id,
    );
  }

  Future<void> onResponder(String id, {required String firstName}) async {
    final r = await _request(id);
    await _notify(
      r['patientId'] as String,
      '$firstName can help!',
      'They offered to help with your ${r['bloodGroup']} request. Tap to contact them.',
      'responder',
      id,
    );
  }

  Future<void> onCompleted(String id) async {
    final r = await _request(id);
    final donorId = r['fulfilledBy'] as String;
    final now = Timestamp.now();
    await db.collection('donations').add({
      'donorId': donorId,
      'requestId': id,
      'date': now,
      'units': 1,
      'place': r['address'] ?? '',
      'source': 'request',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await db.collection('profiles').doc(donorId).update({
      'lastDonationAt': now,
      'donationCount': FieldValue.increment(1),
    });
  }
}

// ---------------------------------------------------------------- helpers --

extension on WidgetTester {
  Future<void> waitFor(Finder f, {int tries = 150}) async {
    for (var i = 0; i < tries; i++) {
      await runAsync(() => Future<void>.delayed(Duration.zero));
      await pump(const Duration(milliseconds: 100));
      if (any(f)) return;
    }
    throw TestFailure('Timed out waiting for $f');
  }

  Future<void> waitGone(Finder f, {int tries = 150}) async {
    for (var i = 0; i < tries; i++) {
      await runAsync(() => Future<void>.delayed(Duration.zero));
      await pump(const Duration(milliseconds: 100));
      if (!any(f)) return;
    }
    throw TestFailure('Still showing $f');
  }

  Future<void> tapOn(Finder f, {bool optional = false}) async {
    if (optional) {
      await pump(const Duration(milliseconds: 200));
      if (!any(f)) return;
    }
    await waitFor(f);
    await ensureVisible(f.first);
    await pump(const Duration(milliseconds: 200));
    await tap(f.first);
    // Let page transitions finish before the next step.
    for (var i = 0; i < 8; i++) {
      await pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> back() => tapOn(find.byType(BackButton));

  Future<void> scrollTo(Finder f) async {
    await waitFor(f);
    await ensureVisible(f.first);
    await pump(const Duration(milliseconds: 300));
  }

  Future<void> type(String hint, String text) async {
    final field = find.widgetWithText(TextFormField, hint);
    await tapOn(field);
    await enterText(field, text);
    await pump(const Duration(milliseconds: 200));
  }

  Future<void> pick(String dropdownHint, String value) async {
    final box = find.ancestor(
      of: find.text(dropdownHint),
      matching: find.byWidgetPredicate((w) => w is DropdownButtonFormField),
    );
    await tapOn(box);
    await pump(const Duration(milliseconds: 800));
    await tap(find.text(value).last);
    await pump(const Duration(milliseconds: 800));
    expect(
      find.text(dropdownHint),
      findsNothing,
      reason: '$dropdownHint not selected',
    );
  }

  Future<void> useCurrentLocation() async {
    await tapOn(find.byTooltip('Use current location'));
    await waitGone(find.textContaining('Address ('));
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String role,
    required String phone,
  }) async {
    await tapOn(find.text('Sign Up'));
    await waitFor(find.widgetWithText(TextFormField, 'Name'));
    await type('Name', name);
    await type('Email', email);
    await type('Password', password);
    await type('Phone (e.g. 0300 1234567)', phone);
    FocusManager.instance.primaryFocus?.unfocus();
    await pump(const Duration(milliseconds: 400));
    await pick('Select Role', role);
    await pick('Blood Group', 'A+');
    await pick('Gender', role == 'Donor' ? 'Female' : 'Male');
    await useCurrentLocation();
    await tapOn(find.widgetWithText(FilledButton, 'Sign Up'));
  }

  Future<void> login(String email) async {
    await waitFor(find.widgetWithText(FilledButton, 'Log in'));
    await type('Email', email);
    await type('Password', password);
    FocusManager.instance.primaryFocus?.unfocus();
    await pump(const Duration(milliseconds: 400));
    await tapOn(find.widgetWithText(FilledButton, 'Log in'));
  }

  Future<void> logout() async {
    await tapOn(find.byIcon(Icons.person_outline_rounded));
    await tapOn(find.widgetWithText(FilledButton, 'Logout'));
    await tapOn(find.widgetWithText(FilledButton, 'Log out'));
    await waitFor(find.widgetWithText(FilledButton, 'Log in'));
  }

  /// Saves a screenshot of the current screen to test/flow_screens/.
  Future<void> shot(String name) async {
    await pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(BloodNestApp),
      matchesGoldenFile('flow_screens/$name.png'),
    );
  }
}
