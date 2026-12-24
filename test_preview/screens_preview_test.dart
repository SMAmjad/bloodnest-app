// Renders every screen with sample data into PNG previews (test_preview/goldens)
// so the UI can be reviewed against the Figma designs without a device.
//
//   flutter test test_preview --update-goldens
//
// Screens that embed a native GoogleMap (request details, map view, location
// picker) can't render in tests and are not included.
import 'dart:io';

import 'package:bloodnest/core/theme/app_theme.dart';
import 'package:bloodnest/features/auth/auth_screen.dart';
import 'package:bloodnest/features/contact/contact_screen.dart';
import 'package:bloodnest/features/donor/record_donation_screen.dart';
import 'package:bloodnest/features/help/help_screen.dart';
import 'package:bloodnest/features/home/home_screen.dart';
import 'package:bloodnest/features/legal/legal_screen.dart';
import 'package:bloodnest/features/hospital/inventory_screen.dart';
import 'package:bloodnest/features/matching/match_results_screen.dart';
import 'package:bloodnest/features/notifications/notifications_screen.dart';
import 'package:bloodnest/features/profile/edit_profile_screen.dart';
import 'package:bloodnest/features/profile/profile_screen.dart';
import 'package:bloodnest/features/requests/post_request_screen.dart';
import 'package:bloodnest/features/requests/requests_screen.dart';
import 'package:bloodnest/features/settings/change_password_screen.dart';
import 'package:bloodnest/features/settings/settings_screen.dart';
import 'package:bloodnest/features/splash/splash_screen.dart';
import 'package:bloodnest/models/blood_group.dart';
import 'package:bloodnest/models/blood_request.dart';
import 'package:bloodnest/models/enums.dart';
import 'package:bloodnest/models/misc_models.dart';
import 'package:bloodnest/models/user_profile.dart';
import 'package:bloodnest/providers/providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final now = DateTime.now();
const clifton = GeoPoint(24.8138, 67.0300);

final patient = UserProfile(
  uid: 'p1',
  name: 'Hassan Ali',
  role: UserRole.patient,
  phone: '0300 1234567',
  bloodGroup: BloodGroup.aPos,
  address: 'Clifton, Karachi, Pakistan',
  location: clifton,
  createdAt: DateTime(2025, 3, 1),
);

final donor = UserProfile(
  uid: 'd1',
  name: 'Ayesha Khan',
  role: UserRole.donor,
  phone: '0321 7654321',
  bloodGroup: BloodGroup.aPos,
  gender: Gender.female,
  address: 'DHA Phase 5, Karachi, Pakistan',
  location: const GeoPoint(24.80, 67.06),
  lastDonationAt: DateTime(2025, 4, 16),
  donationCount: 2,
  createdAt: DateTime(2024, 11, 2),
);

final hospital = UserProfile(
  uid: 'h1',
  name: 'Admin',
  role: UserRole.hospital,
  phone: '021 111 911 911',
  hospitalName: 'Aga Khan University Hospital',
  address: 'Stadium Road, Karachi, Pakistan',
  location: const GeoPoint(24.8925, 67.0747),
  inventory: const {
    BloodGroup.aPos: 6,
    BloodGroup.aNeg: 2,
    BloodGroup.bPos: 8,
    BloodGroup.bNeg: 4,
    BloodGroup.abPos: 3,
    BloodGroup.abNeg: 0,
    BloodGroup.oPos: 5,
    BloodGroup.oNeg: 5,
  },
);

BloodRequest req(
  String id,
  BloodGroup g,
  int units,
  RequestStatus s,
  Duration ago, {
  Urgency urgency = Urgency.high,
  List<String> responders = const [],
}) => BloodRequest(
  id: id,
  patientId: 'p1',
  patientName: 'Hassan Ali',
  patientPhone: '0300 1234567',
  bloodGroup: g,
  units: units,
  urgency: urgency,
  status: s,
  address: 'Clifton, Karachi, Pakistan',
  location: clifton,
  responderIds: responders,
  createdAt: now.subtract(ago),
);

final myRequests = [
  req('r1', BloodGroup.aPos, 2, RequestStatus.pending, Duration.zero),
  req(
    'r2',
    BloodGroup.oNeg,
    1,
    RequestStatus.matched,
    const Duration(hours: 3),
  ),
  req(
    'r3',
    BloodGroup.bPos,
    2,
    RequestStatus.completed,
    const Duration(days: 1),
  ),
  req(
    'r4',
    BloodGroup.abNeg,
    1,
    RequestStatus.completed,
    const Duration(days: 3),
  ),
];

final nearby = [
  NearbyRequest(
    req(
      'n1',
      BloodGroup.aPos,
      2,
      RequestStatus.pending,
      const Duration(minutes: 12),
    ),
    3.2,
  ),
  NearbyRequest(
    req(
      'n2',
      BloodGroup.abPos,
      1,
      RequestStatus.matched,
      const Duration(hours: 2),
      urgency: Urgency.medium,
      responders: ['d1'],
    ),
    6.8,
  ),
];

final donorMatches = [
  MatchResult(profile: donor, distanceKm: 3.2, score: 89, hasResponded: true),
  MatchResult(
    profile: UserProfile(
      uid: 'd2',
      name: 'Bilal Ahmed',
      role: UserRole.donor,
      phone: '0333 0000000',
      bloodGroup: BloodGroup.oNeg,
      location: const GeoPoint(24.85, 67.01),
    ),
    distanceKm: 4.7,
    score: 54,
  ),
];

final hospitalMatches = [
  MatchResult(
    profile: hospital,
    distanceKm: 5.0,
    score: 63,
    compatibleUnits: 18,
  ),
];

List<Override> overridesFor(UserProfile me) => [
  currentUidProvider.overrideWithValue(me.uid),
  authStateProvider.overrideWithValue(const AsyncData(null)),
  currentProfileProvider.overrideWithValue(AsyncData(me)),
  unreadCountProvider.overrideWithValue(const AsyncData(2)),
  notificationsEnabledProvider.overrideWithValue(const AsyncData(true)),
  hasPasswordProvider.overrideWithValue(true),
  myRequestsProvider.overrideWithValue(AsyncData(myRequests)),
  nearbyRequestsProvider.overrideWithValue(AsyncData(nearby)),
  myDonationsProvider.overrideWithValue(
    AsyncData([
      Donation(
        id: 'x1',
        donorId: 'd1',
        date: DateTime(2024, 12, 16),
        requestId: 'r9',
      ),
      Donation(
        id: 'x2',
        donorId: 'd1',
        date: DateTime(2024, 5, 28),
        place: 'Indus Hospital blood bank',
      ),
    ]),
  ),
  notificationsProvider.overrideWithValue(
    AsyncData([
      AppNotification(
        id: 'a',
        title: 'You\'re eligible to donate again!',
        body: '',
        read: false,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      AppNotification(
        id: 'b',
        title: 'New patient nearby needs your blood group!',
        body: 'A+ blood needed near Clifton, Karachi.',
        read: false,
        requestId: 'n1',
        createdAt: now.subtract(const Duration(hours: 4)),
      ),
      AppNotification(
        id: 'c',
        title: 'Request successfully posted.',
        body: '',
        read: true,
        createdAt: now.subtract(const Duration(hours: 8)),
      ),
    ]),
  ),
  donorMatchesProvider.overrideWith((ref, id) async => donorMatches),
  hospitalMatchesProvider.overrideWith((ref, id) async => hospitalMatches),
];

Future<void> loadFonts() async {
  final root =
      Platform.environment['FLUTTER_ROOT'] ?? 'E:/MOBILE-APPS/_SDK/flutter';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String f) async =>
      ByteData.view((await File('$dir/$f').readAsBytes()).buffer);

  final roboto = FontLoader('Roboto');
  for (final f in [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
    'roboto-black.ttf',
  ]) {
    roboto.addFont(read(f));
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(read('materialicons-regular.otf'))).load();
}

Future<void> shoot(
  WidgetTester tester,
  String name,
  Widget screen, {
  UserProfile? me,
  Future<void> Function(WidgetTester)? before,
}) async {
  tester.view.physicalSize = const Size(1170, 2532); // iPhone 13/14
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: overridesFor(me ?? patient),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(fontFamily: 'Roboto'),
        home: screen,
      ),
    ),
  );
  await tester.runAsync(() async {
    final ctx = tester.element(find.byType(Scaffold).first);
    await precacheImage(const AssetImage('assets/images/logo.png'), ctx);
  });
  await tester.pump(const Duration(milliseconds: 50));
  if (before != null) await before(tester);
  await tester.pump(const Duration(milliseconds: 400));
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  setUpAll(loadFonts);

  testWidgets('01 splash', (t) => shoot(t, '01_splash', const SplashScreen()));
  testWidgets('02 login', (t) => shoot(t, '02_login', const AuthScreen()));
  testWidgets(
    '03 signup',
    (t) => shoot(
      t,
      '03_signup',
      const AuthScreen(),
      before: (t) async {
        await t.tap(find.text('Sign Up').first);
        await t.pump(const Duration(milliseconds: 300));
      },
    ),
  );
  testWidgets(
    '04 patient dashboard',
    (t) => shoot(t, '04_patient_dashboard', const HomeScreen()),
  );
  testWidgets(
    '05 donor dashboard',
    (t) => shoot(t, '05_donor_dashboard', const HomeScreen(), me: donor),
  );
  testWidgets(
    '06 hospital dashboard',
    (t) => shoot(t, '06_hospital_dashboard', const HomeScreen(), me: hospital),
  );
  testWidgets(
    '07 post request',
    (t) => shoot(t, '07_post_request', const PostRequestScreen()),
  );
  testWidgets(
    '08 match results',
    (t) =>
        shoot(t, '08_match_results', const MatchResultsScreen(requestId: 'r1')),
  );
  testWidgets(
    '09 contact',
    (t) => shoot(
      t,
      '09_contact',
      ContactScreen(uid: 'd1', match: donorMatches.first),
    ),
  );
  testWidgets(
    '10 profile donor',
    (t) => shoot(t, '10_profile', const ProfileScreen(), me: donor),
  );
  testWidgets(
    '11 notifications',
    (t) => shoot(t, '11_notifications', const NotificationsScreen()),
  );
  testWidgets('12 help', (t) => shoot(t, '12_help', const HelpScreen()));
  testWidgets(
    '13 settings',
    (t) => shoot(t, '13_settings', const SettingsScreen()),
  );
  testWidgets(
    '14 nearby requests (donor)',
    (t) => shoot(t, '14_nearby_requests', const RequestsScreen(), me: donor),
  );
  testWidgets(
    '15 my requests (patient)',
    (t) => shoot(t, '15_my_requests', const RequestsScreen()),
  );
  testWidgets(
    '16 inventory',
    (t) => shoot(t, '16_inventory', const InventoryScreen(), me: hospital),
  );
  testWidgets(
    '17 edit profile',
    (t) => shoot(t, '17_edit_profile', const EditProfileScreen(), me: donor),
  );
  testWidgets(
    '18 record donation',
    (t) =>
        shoot(t, '18_record_donation', const RecordDonationScreen(), me: donor),
  );
  testWidgets(
    '19 change password',
    (t) => shoot(t, '19_change_password', const ChangePasswordScreen()),
  );
  testWidgets(
    '20 profile hospital',
    (t) => shoot(t, '20_profile_hospital', const ProfileScreen(), me: hospital),
  );
  testWidgets(
    '21 privacy',
    (t) => shoot(t, '21_privacy', const LegalScreen(doc: LegalDoc.privacy)),
  );
}
