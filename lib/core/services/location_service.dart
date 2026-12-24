import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

enum LocationIssue { serviceDisabled, denied, deniedForever }

class LocationException implements Exception {
  const LocationException(this.issue);
  final LocationIssue issue;

  String get message => switch (issue) {
    LocationIssue.serviceDisabled =>
      'Location is turned off. Please turn on GPS and try again.',
    LocationIssue.denied =>
      'Location permission is needed to find blood donors near you.',
    LocationIssue.deniedForever =>
      'Location permission is blocked. Please allow it from app settings.',
  };

  @override
  String toString() => message;
}

/// Wraps GPS, permissions and (reverse) geocoding.
class LocationService {
  late final _geocoding = Geocoding();

  Future<bool> hasPermission() async {
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  /// Gets the current position, asking for permission when needed.
  /// Throws [LocationException] when location can't be used.
  Future<GeoPoint> currentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(LocationIssue.serviceDisabled);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationException(LocationIssue.denied);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(LocationIssue.deniedForever);
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on TimeoutException {
      // Weak GPS (e.g. indoors): fall back to a recent known fix.
      final last = await Geolocator.getLastKnownPosition();
      final age = last == null
          ? null
          : DateTime.now().difference(last.timestamp).abs();
      if (last != null && age! < const Duration(minutes: 10)) {
        return GeoPoint(last.latitude, last.longitude);
      }
      rethrow;
    }
  }

  /// Opens the right settings screen for the given [issue].
  Future<void> openSettingsFor(LocationIssue issue) =>
      issue == LocationIssue.serviceDisabled
      ? Geolocator.openLocationSettings()
      : Geolocator.openAppSettings();

  /// Human friendly address for a point, e.g. "Clifton, Karachi, Pakistan".
  /// Returns an empty string when the address can't be resolved.
  Future<String> addressFor(GeoPoint point) async {
    try {
      final placemarks = await _geocoding
          .placemarkFromCoordinates(point.latitude, point.longitude)
          .timeout(const Duration(seconds: 8));
      if (placemarks.isEmpty) return '';
      final p = placemarks.first;
      final parts = <String?>[
        p.subLocality,
        p.locality,
        p.country,
      ].where((s) => s != null && s.trim().isNotEmpty).cast<String>();
      final unique = <String>[];
      for (final part in parts) {
        if (!unique.contains(part)) unique.add(part);
      }
      return unique.join(', ');
    } catch (_) {
      return '';
    }
  }

  /// Distance between two points in kilometres.
  static double distanceKm(GeoPoint a, GeoPoint b) =>
      Geolocator.distanceBetween(
        a.latitude,
        a.longitude,
        b.latitude,
        b.longitude,
      ) /
      1000;
}
