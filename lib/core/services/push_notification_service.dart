import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../constants/app_constants.dart';

/// Handles FCM: permission, device token registration, foreground display
/// and opening the right screen when a notification is tapped.
class PushNotificationService {
  PushNotificationService(this._db);

  final FirebaseFirestore _db;
  late final _messaging = FirebaseMessaging.instance;
  final _local = FlutterLocalNotificationsPlugin();

  /// Called with a request id when the user taps a notification.
  void Function(String requestId)? onOpenRequest;

  /// Request opened from a notification before the router was ready.
  String? pendingRequestId;

  bool _initialized = false;
  String? _registeredUid;
  final _subs = <StreamSubscription<dynamic>>[];
  StreamSubscription<String>? _tokenRefreshSub;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _openRequest(response.payload),
    );

    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            AppConstants.emergencyChannelId,
            AppConstants.emergencyChannelName,
            description: 'Urgent blood requests from people near you',
            importance: Importance.high,
          ),
        );

    // iOS shows banners itself while the app is open.
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    _subs
      ..add(FirebaseMessaging.onMessage.listen(_showForeground))
      ..add(
        FirebaseMessaging.onMessageOpenedApp.listen(
          (m) => _openRequest(m.data['requestId'] as String?),
        ),
      );

    final initial = await _messaging.getInitialMessage();
    _openRequest(initial?.data['requestId'] as String?);
  }

  /// Asks for permission and stores this device's token for [uid].
  Future<void> registerUser(String uid) async {
    if (_registeredUid == uid) return;
    _registeredUid = uid;
    try {
      await _messaging.requestPermission();
      final token = await _messaging.getToken();
      if (token != null) await _saveToken(uid, token);
      _tokenRefreshSub ??= _messaging.onTokenRefresh.listen((t) {
        if (_registeredUid != null) _saveToken(_registeredUid!, t);
      });
    } catch (e) {
      // Missing APNs setup on iOS simulators etc. must never break the app.
      debugPrint('Push registration failed: $e');
    }
  }

  /// Removes this device's token so a signed-out user gets no pushes.
  Future<void> unregisterUser() async {
    final uid = _registeredUid;
    _registeredUid = null;
    if (uid == null) return;
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await _db.collection(Collections.users).doc(uid).update({
          'fcmTokens': FieldValue.arrayRemove([token]),
        });
      }
      await _messaging.deleteToken();
    } catch (e) {
      debugPrint('Push unregister failed: $e');
    }
  }

  Future<void> _saveToken(String uid, String token) =>
      _db.collection(Collections.users).doc(uid).set({
        'fcmTokens': FieldValue.arrayUnion([token]),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

  Future<void> _showForeground(RemoteMessage message) async {
    final n = message.notification;
    if (n == null || defaultTargetPlatform == TargetPlatform.iOS) return;
    await _local.show(
      id: message.hashCode,
      title: n.title,
      body: n.body,
      payload: message.data['requestId'] as String?,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          AppConstants.emergencyChannelId,
          AppConstants.emergencyChannelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  void _openRequest(String? requestId) {
    if (requestId == null || requestId.isEmpty) return;
    final handler = onOpenRequest;
    if (handler == null) {
      pendingRequestId = requestId;
    } else {
      handler(requestId);
    }
  }
}
