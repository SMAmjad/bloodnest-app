// Host-side driver for `flutter drive` (lets the end-to-end test run against
// an APK that was built beforehand). See README → Testing.
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver();
