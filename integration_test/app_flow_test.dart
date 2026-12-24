// Full user journey on a real Android device/emulator against the Firebase
// Emulator Suite (Auth + Firestore + Cloud Functions). See README → Testing.
//
//   flutter test integration_test -d emulator-5554 \
//       --dart-define=USE_FIREBASE_EMULATOR=true
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bloodnest/data/profile_repository.dart';
import 'package:bloodnest/features/profile/profile_photo.dart';
import 'package:bloodnest/main.dart' as app;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

final _run = DateTime.now().millisecondsSinceEpoch;
final donorEmail = 'donor$_run@test.com';
final patientEmail = 'patient$_run@test.com';
const password = 'Passw0rd!';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('donor and patient complete a blood request end to end', (
    t,
  ) async {
    app.main();
    await t.waitFor(
      find.text('Login or create an account\nto find and donate blood'),
    );

    // 1. Donor signs up.
    await t.signUp(
      name: 'Ayesha Khan',
      email: donorEmail,
      role: 'Donor',
      phone: '03211234567',
    );
    await t.waitFor(find.text("DONOR'S DASHBOARD"));
    await t.logout();

    // 2. Patient signs up and posts a request.
    await t.signUp(
      name: 'Hassan Ali',
      email: patientEmail,
      role: 'Patient',
      phone: '03001234567',
    );
    await t.waitFor(find.text("PATIENT'S DASHBOARD"));
    await t.tapOn(find.text('Post Emergency Blood Request'));
    await t.waitFor(find.text('Post Blood Request'));
    // Location is detected automatically from GPS.
    await t.waitGone(find.text('Where is the blood needed?'));
    await t.tapOn(find.text('SUBMIT'));
    await t.waitFor(find.text('Request Details'));
    await t.waitFor(find.text('Pending'));

    // Cloud Function alerted the nearby donor and confirmed to the patient.
    await t.tapOn(find.byType(BackButton));
    await t.waitFor(find.textContaining('A+ blood, 1 unit'));
    await t.tapOn(find.byTooltip('Notifications'));
    await t.waitFor(find.text('Request successfully posted'));
    await t.waitFor(find.textContaining('We alerted 1 donor(s)'));
    await t.tapOn(find.byType(BackButton));

    // Smart match lists the donor.
    await t.tapOn(find.text('View Matched Donors / Hospitals'));
    await t.waitFor(find.text('Smart Match Results'));
    await t.waitFor(find.text('Ayesha Khan'));
    await t.tapOn(find.byType(BackButton));
    await t.logout();

    // 3. Donor sees the alert + nearby request and offers help.
    await t.login(donorEmail);
    await t.waitFor(find.text("DONOR'S DASHBOARD"));
    await t.tapOn(find.byTooltip('Notifications'));
    await t.waitFor(find.textContaining('A+ blood needed'));
    await t.tapOn(find.byType(BackButton));
    await t.tapOn(find.byIcon(Icons.water_drop_outlined));
    await t.waitFor(find.text('1 unit needed'));
    await t.tapOn(find.text('1 unit needed'));
    await t.waitFor(find.text('I can help'));
    await t.tapOn(find.text('I can help'));
    await t.tapOn(find.text('Yes, I can help'));
    await t.waitFor(find.textContaining('You offered to help'));
    await t.tapOn(find.byType(BackButton));
    await t.logout();

    // 4. Patient is notified and confirms the donation.
    await t.login(patientEmail);
    await t.waitFor(find.text("PATIENT'S DASHBOARD"));
    await t.waitFor(find.text('Matched'));
    await t.tapOn(find.byTooltip('Notifications'));
    await t.waitFor(find.text('Ayesha can help!'));
    await t.tapOn(find.text('Ayesha can help!'));
    await t.waitFor(find.text('Request Details'));
    await t.waitFor(find.textContaining('Offered to help (1)'));
    await t.scrollTo(find.text('I received the blood'));
    await t.tapOn(find.text('I received the blood'));
    final inDialog = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Ayesha Khan'),
    );
    await t.tapOn(inDialog);
    await t.tapOn(find.text('Complete'));
    await t.waitFor(find.text('Completed'));
    await t.tapOn(find.byType(BackButton));
    await t.tapOn(find.byType(BackButton));
    await t.logout();

    // 5. Donor's history was credited by the Cloud Function.
    await t.login(donorEmail);
    await t.waitFor(find.text("DONOR'S DASHBOARD"));
    await t.waitFor(find.text('Helped with 1 request'));
    await t.waitFor(find.textContaining('Eligible from'));
    await t.logout();

    // 6. First Google sign-in -> "Complete your profile" -> dashboard.
    //    (The Auth emulator accepts an unsigned Google ID token.)
    await FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(
        idToken: jsonEncode({
          'sub': 'google-$_run',
          'email': 'zara$_run@gmail.com',
          'email_verified': true,
          'name': 'Zara Ahmed',
        }),
      ),
    );
    await t.waitFor(find.text('Complete your profile'));
    expect(find.text('Zara Ahmed'), findsWidgets, reason: 'name prefilled');
    await t.type('Phone (e.g. 0300 1234567)', '03451234567');
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump(const Duration(milliseconds: 400));
    await t.pick('Select Role', 'Patient');
    await t.pick('Blood Group', 'B+');
    await t.pick('Gender', 'Female');
    await t.useCurrentLocation();
    await t.tapOn(find.widgetWithText(FilledButton, 'Continue'));
    await t.waitFor(find.text("PATIENT'S DASHBOARD"));
    await t.waitFor(find.text('Welcome, Zara'));

    // 7. Profile photo: upload shows it, "Remove photo" removes it.
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final photo = await t.runAsync(_samplePhoto);
    await t.runAsync(
      () => ProfileRepository(
        FirebaseFirestore.instance,
        FirebaseStorage.instance,
      ).uploadPhoto(uid, photo!),
    );
    await t.tapOn(find.byIcon(Icons.person_outline_rounded));
    final avatarImage = find.descendant(
      of: find.byType(EditableAvatar),
      matching: find.byType(Image),
    );
    await t.waitFor(avatarImage);
    await t.tapOn(find.byType(EditableAvatar));
    await t.tapOn(find.text('Remove photo'));
    await t.tapOn(find.widgetWithText(FilledButton, 'Remove'));
    await t.waitGone(avatarImage);
    await t.waitFor(find.text('ZA')); // initials are back
  });
}

/// A small generated image saved as a temp file.
Future<File> _samplePhoto() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawCircle(
    const Offset(100, 100),
    90,
    ui.Paint()..color = const Color(0xFFD63A36),
  );
  final image = await recorder.endRecording().toImage(200, 200);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return File('${Directory.systemTemp.path}/sample_avatar.jpg')
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

extension on WidgetTester {
  Future<void> waitFor(
    Finder f, {
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await pump(const Duration(milliseconds: 200));
      if (any(f)) return;
    }
    throw TestFailure('Timed out waiting for $f');
  }

  Future<void> waitGone(
    Finder f, {
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await pump(const Duration(milliseconds: 200));
      if (!any(f)) return;
    }
    throw TestFailure('Still showing $f');
  }

  Future<void> tapOn(Finder f) async {
    await waitFor(f);
    await ensureVisible(f.first);
    await pump(const Duration(milliseconds: 200));
    await tap(f.first);
    await pump(const Duration(milliseconds: 400));
  }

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
    // The open menu is the last route; its item is the last match.
    await tap(find.text(value).last);
    await pump(const Duration(milliseconds: 800));
    expect(
      find.text(dropdownHint),
      findsNothing,
      reason: '$dropdownHint not selected',
    );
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

  /// Taps the GPS button until the address is filled. A tap can miss while
  /// the form is still settling after a scroll, so it retries.
  Future<void> useCurrentLocation() async {
    final empty = find.textContaining('Address (');
    final button = find.byTooltip('Use current location');
    for (var attempt = 0; attempt < 4; attempt++) {
      await waitFor(button, timeout: const Duration(seconds: 60));
      await ensureVisible(button.first);
      await pump(const Duration(seconds: 1));
      await tap(button.first, warnIfMissed: false);
      try {
        await waitGone(empty, timeout: const Duration(seconds: 25));
        return;
      } on TestFailure {
        // Missed tap or slow GPS: try again.
      }
    }
    throw TestFailure('Location was never filled in');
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
}
