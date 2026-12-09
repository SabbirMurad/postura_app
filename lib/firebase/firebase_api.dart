import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:posture_detector_app/helpers/app_helper.dart';
import 'package:posture_detector_app/routes.dart';
import 'package:posture_detector_app/services/network/custom_http.dart';
import 'package:posture_detector_app/utils/l10n.dart';
import 'package:posture_detector_app/utils/print_helper.dart';

// Push notifications from the Postura server (Firebase Cloud Messaging).
//
// The server sends a push together with an in-app notification, for example a
// certificate renewal reminder or "your assessment has been reviewed". Each
// push carries `type` and `notification_id` in its data, which decide where a
// tap leads and which in-app notification it marks read.

// ── Notification channel ──────────────────────────────────────────────────────

// The id must match ANDROID_CHANNEL on the server (integrations/firebase.rs).
// A getter so the name and description (shown in the phone's notification
// settings) follow the selected language.
AndroidNotificationChannel get android_channel => AndroidNotificationChannel(
  'high_importance_channel',
  l10n.genNotificationChannelName,
  description: l10n.genNotificationChannelDescription,
  importance: Importance.high,
);

final _local_notifications = FlutterLocalNotificationsPlugin();

/// Unread in-app notifications, for the badge on the Notifications row.
final ValueNotifier<int> unread_notifications = ValueNotifier<int>(0);

// ── Push service ──────────────────────────────────────────────────────────────

class PushService {
  PushService._();
  static final instance = PushService._();

  final _messaging = FirebaseMessaging.instance;

  /// A tap that arrived before the home screen was shown (app opened from a
  /// notification). Handled once home appears.
  Map<String, dynamic>? _pending;
  bool _home_ready = false;

  /// Call once at startup, after Firebase.initializeApp.
  Future<void> init() async {
    try {
      await _local_notifications.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload == null || payload.isEmpty) return;
          try {
            _open(Map<String, dynamic>.from(jsonDecode(payload) as Map));
          } catch (_) {}
        },
      );
      await _local_notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(android_channel);

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // While the app is open: Android shows nothing by itself, so show it.
      FirebaseMessaging.onMessage.listen(_show_in_foreground);
      // Tapped while the app was in the background.
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));
      // Tapped while the app was closed.
      final initial = await _messaging.getInitialMessage();
      if (initial != null) _open(initial.data);

      _messaging.onTokenRefresh.listen((_) => register_token());
    } catch (e) {
      printLine('PushService.init error: $e');
    }
  }

  /// Ask for permission and tell the server where to send this person's
  /// pushes, with the app's language so they arrive in it. Only re-sent when
  /// the token or the language changed, unless [force].
  Future<void> register_token({bool force = false}) async {
    try {
      final access = await AppHelper.instance.getAccessToken();
      if (access == null || access.isEmpty) return;

      await _messaging.requestPermission();
      final token = await _messaging.getToken();
      if (token == null) return;

      final language = await AppHelper.instance.getLanguage() ?? 'en';
      final registered = '$token|$language';
      if (!force && await AppHelper.instance.getFcmToken() == registered) {
        return;
      }

      final response = await CustomHttp.post(
        endpoint: 'notifications/fcm/register/',
        body: {
          'token': token,
          'platform': Platform.isIOS ? 'ios' : 'android',
          'language': language,
        },
        showFloatingError: false,
      );
      if (response.ok) await AppHelper.instance.setFcmToken(registered);
    } catch (e) {
      printLine('PushService.register_token error: $e');
    }
  }

  /// The home screen is showing: handle a tap that opened the app, and
  /// refresh the unread badge.
  void home_ready() {
    _home_ready = true;
    refresh_unread();
    final pending = _pending;
    _pending = null;
    if (pending != null) _navigate(pending);
  }

  /// Forget the session state on log out.
  void reset() {
    _home_ready = false;
    _pending = null;
    unread_notifications.value = 0;
  }

  Future<void> refresh_unread() async {
    try {
      final response = await CustomHttp.get(
        endpoint: 'notifications/unread-count/',
        showFloatingError: false,
      );
      if (!response.ok) return;
      final count = response.data?['data']?['unread_count'];
      if (count is int) unread_notifications.value = count;
    } catch (_) {}
  }

  Future<void> mark_read(String? notification_id) async {
    if (notification_id == null || notification_id.isEmpty) return;
    final response = await CustomHttp.post(
      endpoint: 'notifications/$notification_id/read/',
      showFloatingError: false,
    );
    if (response.ok) await refresh_unread();
  }

  /// Where a notification leads, or null to stay where the person is.
  static String? route_for(String? type) {
    switch (type) {
      case 'certificate_expiring':
      case 'certificate_expired':
        return AppRoute.elearning;
      default:
        // review_signed: the result shows on the home screen.
        return null;
    }
  }

  void _open(Map<String, dynamic> data) {
    unawaited(mark_read(data['notification_id'] as String?));
    if (_home_ready) {
      _navigate(data);
    } else {
      _pending = data;
    }
  }

  void _navigate(Map<String, dynamic> data) {
    final route = route_for(data['type'] as String?);
    if (route != null) AppRoute.push(route);
  }

  Future<void> _show_in_foreground(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title'] as String?;
    final body = notification?.body ?? message.data['body'] as String?;
    if (title == null && body == null) return;
    refresh_unread();

    // iOS shows foreground pushes itself (presentation options above).
    if (Platform.isIOS) return;

    await _local_notifications.show(
      message.messageId?.hashCode ?? message.hashCode,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          android_channel.id,
          android_channel.name,
          channelDescription: android_channel.description,
          icon: '@mipmap/ic_launcher',
          color: const Color(0xFF9A79F5),
          priority: Priority.high,
          importance: Importance.high,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }
}
