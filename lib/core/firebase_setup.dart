import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Local development / automated tests against the Firebase Emulator Suite:
///
///   firebase emulators:start --project demo-bloodnest
///   flutter run --dart-define=USE_FIREBASE_EMULATOR=true
///
/// Never enabled in release builds.
const useFirebaseEmulator =
    !kReleaseMode && bool.fromEnvironment('USE_FIREBASE_EMULATOR');

/// Host of the machine running the emulators. 10.0.2.2 is the host computer
/// as seen from the Android emulator.
const _emulatorHost = String.fromEnvironment(
  'FIREBASE_EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);

const _demoOptions = FirebaseOptions(
  apiKey: 'demo-api-key',
  appId: '1:000000000000:android:0000000000000000',
  messagingSenderId: '000000000000',
  projectId: 'demo-bloodnest',
  storageBucket: 'demo-bloodnest.appspot.com',
);

Future<void> initFirebase() async {
  if (!useFirebaseEmulator) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    return;
  }
  await Firebase.initializeApp(options: _demoOptions);
  await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
  await FirebaseStorage.instance.useStorageEmulator(_emulatorHost, 9199);
}
