/// App-wide constants. Keep business rules here so they are easy to tune.
abstract final class AppConstants {
  static const appName = 'BloodNest';

  /// Radius (in km) used to find donors, hospitals and requests nearby.
  static const matchRadiusKm = 15.0;

  /// Minimum gap between two whole-blood donations.
  static const donationIntervalDays = 90;

  /// A donor's saved location is refreshed only after moving this far.
  static const locationUpdateThresholdKm = 0.5;

  /// Donor locations are rounded before being made visible to other users,
  /// so nobody can see a donor's exact home (3 decimals ≈ 110 m).
  static const publicLocationDecimals = 3;

  static const maxUnitsPerRequest = 10;

  static const supportEmail = 'support@bloodnest.io';

  /// Android notification channel used for emergency request pushes.
  /// Must match the channel id sent by Cloud Functions.
  static const emergencyChannelId = 'emergency_requests';
  static const emergencyChannelName = 'Emergency blood requests';
}

/// Firestore collection names.
abstract final class Collections {
  static const users = 'users';
  static const profiles = 'profiles';
  static const requests = 'blood_requests';
  static const donations = 'donations';
  static const notifications = 'notifications';
}
