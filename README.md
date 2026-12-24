# BloodNest

A Flutter + Firebase app that connects patients who need blood with compatible donors and hospitals within **15 km**.

- **Patients** post emergency requests and see ranked matches, a map, and call/SMS buttons.
- **Donors** get push alerts for nearby requests they can serve, offer help, and track their donation history and 90-day eligibility.
- **Hospitals** manage their blood inventory and see nearby requests.

## Tech

| Layer | Choice |
|---|---|
| App | Flutter 3.50 (`material_ui`), Riverpod 3, go_router |
| Auth / DB | Firebase Auth (email, Google, Apple), Cloud Firestore, Cloud Storage (profile photos) |
| Geo queries | geohash via `geoflutterfire_plus` (app) and `geofire-common` (functions) |
| Push | Firebase Cloud Messaging + Cloud Functions (Node 22, TypeScript) |
| Maps | `google_maps_flutter`, `geolocator`, `geocoding` |

## Project layout

```
lib/
  core/        constants, theme, services (location, push, launcher), shared widgets
  models/      BloodGroup (compatibility rules), UserProfile, BloodRequest, …
  data/        repositories + MatchingService (scoring)
  providers/   Riverpod providers and session helpers
  router/      go_router config with auth redirects
  features/    one folder per screen group
functions/     Cloud Functions (alerts, responder notifications, donation credit, reminders)
firestore.rules / firestore.indexes.json / storage.rules
integration_test/  full user journey on a device against the Firebase emulators
test_preview/      renders every screen to PNG for design review
```

## Firestore data model

| Path | Who can read | Purpose |
|---|---|---|
| `users/{uid}` | owner | email, FCM tokens, notification setting |
| `users/{uid}/notifications/{id}` | owner | in-app notifications (written by functions) |
| `profiles/{uid}` | signed-in users | public profile used for matching. Donor coordinates are rounded to ~110 m |
| `blood_requests/{id}` | signed-in users | requests with `geo {geopoint, geohash}`, `responderIds`, `status` |
| `donations/{id}` | the donor | donation history |
| Storage `profile_photos/{uid}.jpg` | signed-in users | profile picture (owner writes, max 5 MB) |

## Setup

1. **Firebase project**: create one at <https://console.firebase.google.com>. Then:
   - Enable **Authentication → Sign-in method**: **Email/Password**, **Google** and **Apple**.
     - Google on Android needs the app's SHA-1 (step 3). On iOS, add `GIDClientID` (the `CLIENT_ID` from `GoogleService-Info.plist`) to `ios/Runner/Info.plist`. Also add the `REVERSED_CLIENT_ID` as a URL scheme in Xcode (Runner → Info → URL Types).
     - Apple needs an Apple Developer account. Enable *Sign in with Apple* for the App ID and add the capability in Xcode. For Android, also create a Services ID and fill it in on the Firebase Apple provider page.
   - Enable **Storage** (same region as Firestore).
   - Create a **Firestore** database in region **asia-south1 (Mumbai)**. If you pick another region, change `REGION` in `functions/src/index.ts` to match.
   - Upgrade to the **Blaze** plan. Cloud Functions need it, and the free tier covers normal use.
2. **Connect the app**:
   ```sh
   npm i -g firebase-tools
   dart pub global activate flutterfire_cli
   firebase login
   flutterfire configure --project=<project-id> --platforms=android,ios \
       --android-package-name=com.bloodnest.app --ios-bundle-id=com.bloodnest.app
   ```
   This overwrites `lib/firebase_options.dart` and adds `google-services.json`.
3. **Add the Android SHA-1** (needed for some Firebase features) in Firebase → Project settings → Android app:
   ```sh
   cd android && ./gradlew signingReport
   ```
4. **Deploy the backend**:
   ```sh
   firebase use --add <project-id>
   firebase deploy --only firestore:rules,firestore:indexes,storage,functions
   ```
5. **Google Maps key**: in Google Cloud Console (same project), enable *Maps SDK for Android* and *Maps SDK for iOS*, then create an API key. Restrict it to those APIs and to your app's package name and SHA-1. Put the key in:
   - `android/local.properties` → `MAPS_API_KEY=...`
   - `ios/Flutter/Secrets.xcconfig` → `MAPS_API_KEY = ...`

   Neither file is committed to git.
6. **iOS push** (when building for iPhone): upload an APNs key in Firebase → Cloud Messaging, and enable the *Push Notifications* capability in Xcode.
7. Run the app: `flutter run`

## Release (Android)

Create a keystore and `android/key.properties`:

```
storePassword=…
keyPassword=…
keyAlias=upload
storeFile=C:/path/to/upload-keystore.jks
```

Then run `flutter build appbundle`. Add the release (and Play App Signing) SHA-1 to Firebase and to the Maps key restrictions.

Play Console asks for a **public Privacy Policy URL** and an **account deletion** link. The policy text is in `lib/features/legal/legal_screen.dart` (also shown in the app under Settings, Help and on Sign Up). Publish the same text on a web page, for example with Firebase Hosting or Google Sites, and paste that URL into Play Console. In-app deletion is under Settings → Delete account. It removes the profile, photo, notifications and donation history, and cancels open requests.

## Business rules (see `lib/core/constants/app_constants.dart`)

- Match radius: 15 km
- Donation interval: 90 days
- Donor location is refreshed when the app opens and the donor has moved more than 500 m. Only foreground location is used, never background tracking.
- Match score (0–100): proximity 50, already offered help 30, exact blood group 10, eligible/available 10 for donors or full stock 10 for hospitals.

## Sign-in

- **Email/password**, **Google** and **Apple** are on both the Login and Sign Up tabs.
- A first-time Google or Apple user is sent to **Complete your profile** (role, phone, blood group, location). Their name and photo come from the provider.
- Profile tab: tap the photo to take, choose, crop (circle), re-crop or remove a profile picture.

## Testing

| What | Command |
|---|---|
| Unit tests + full user journey on the PC (no phone/emulator needed) | `flutter test` |
| Firestore rules + Cloud Functions (39 tests, emulators) | `cd functions && npm run test:emulator` |
| Screen previews for design review | `flutter test test_preview --update-goldens` → `test_preview/goldens/` |
| Full user journey on an Android emulator | see below |

`test/app_flow_test.dart` runs the real app (router, screens, repositories, geo queries, matching) against in-memory Firebase fakes. It needs no device. Cloud Function writes are reproduced in the test in the same shape as `functions/src/index.ts`; the functions themselves are covered by the emulator tests. It saves a screenshot of each step to `test/flow_screens/` (refresh them with `--update-goldens`).

The on-device journey covers donor/patient sign-up, posting a request, Cloud Function alerts, smart match, the donor offering help, the patient completing the request, donation credit, Google first sign-in → Complete profile, and profile photo upload/remove:

```sh
firebase emulators:start --project demo-bloodnest --only auth,firestore,functions,storage
flutter test integration_test -d emulator-5554 --dart-define=USE_FIREBASE_EMULATOR=true
```

The emulator needs location and notification permissions granted, and a GPS fix set (`adb emu geo fix 67.03 24.8138`).
`--dart-define=USE_FIREBASE_EMULATOR=true` also works with `flutter run` for local development. It is ignored in release builds.

## License

MIT. See [LICENSE](LICENSE).
