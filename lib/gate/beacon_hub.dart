import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'ua_forge.dart';
import 'vault_store.dart';

// ============================================================
// BEACON HUB — Firebase Messaging + local notification display
// ============================================================
// Cold-start push taps (app was killed) STASH the URL in the vault
// so the router opens it on next boot. Warm taps (background /
// foreground) forward the URL live via [onNavigate] without persisting
// it — push destinations are one-time by contract.
//
// The Android notification channel id `beaconChannelId` must match
// the `default_notification_channel_id` meta-data value in
// AndroidManifest.xml. The small icon is a dedicated flame drawable
// (`@drawable/ic_notification`), never the launcher silhouette — see
// .cursor/rules/gray_part_pitfalls.md §15.
// ============================================================

// Project-unique channel identity — the string appears in the compiled
// AndroidManifest as well; keep them in lockstep on any rename.
const String beaconChannelId = 'jhat_beacon_ch1';
const String beaconChannelName = 'Joker Hat notifications';
const String _beaconSmallIcon = '@drawable/ic_notification';

@pragma('vm:entry-point')
Future<void> _isolateBgHandler(RemoteMessage message) async {
  // Background notifications are rendered by the OS. Cold-tap
  // routing happens on the next main-isolate boot, warm taps arrive
  // via `onMessageOpenedApp` — nothing else to do here.
}

class BeaconHub {
  BeaconHub(this._vault);

  final VaultStore _vault;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fm;
  String? _token;
  bool _armed = false;

  /// Fired for warm / foreground taps — router loads the URL live.
  void Function(String url)? onNavigate;

  /// Fired when FCM rotates the token; the router uses it to re-POST
  /// the portal body with the fresh value.
  void Function(String token)? onTokenRefreshed;

  String? get token => _token;

  Future<void> arm() async {
    if (_armed) return;
    try {
      // Ensure Firebase is initialised even if main() failed silently
      // (missing google-services.json etc.) — otherwise messaging
      // stays uninitialised and permissions never fire.
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_isolateBgHandler);

      await _configureLocal();

      _token = await _fm!.getToken();
      _fm!.onTokenRefresh.listen((String next) {
        _token = next;
        onTokenRefreshed?.call(next);
      });

      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

      final RemoteMessage? initial = await _fm!.getInitialMessage();
      if (initial != null) await _onColdTap(initial);

      _armed = true;
    } catch (_) {
      // Firebase not configured yet — push stays dormant, gate continues.
    }
  }

  Future<void> _configureLocal() async {
    const AndroidInitializationSettings androidInit =
        AndroidInitializationSettings(_beaconSmallIcon);
    const DarwinInitializationSettings iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: iosInit,
      ),
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final String? payload = response.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? url = data['url'] as String?;
          if (url != null && url.isNotEmpty) onNavigate?.call(url);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? plugin =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await plugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          beaconChannelId,
          beaconChannelName,
          description: 'Alerts and offers from Joker Hat',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Asks the OS for notification permission (Android 13+ dialog).
  /// Records an OS-blocked flag when the user hits Deny so the promo
  /// screen never loops.
  Future<bool> askForConsent() async {
    if (_fm == null) return false;
    final NotificationSettings settings = await _fm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _vault.writeNotifyGranted(granted);
    if (status == AuthorizationStatus.denied) {
      await _vault.writeNotifyOsBlocked();
    }
    return granted;
  }

  void _onForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _fetchImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          beaconChannelId,
          beaconChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _beaconSmallIcon,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      beaconChannelId,
      beaconChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _beaconSmallIcon,
    );

    await _local.show(
      id: n.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  Future<void> _onColdTap(RemoteMessage message) async {
    final String? url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) {
      await _vault.stashPendingDestination(url);
    }
  }

  void _onWarmTap(RemoteMessage message) {
    final String? url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) {
      onNavigate?.call(url);
    }
  }

  Future<Uint8List?> _fetchImage(String url) async {
    try {
      final dynamic res = await forgedHttp
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes as Uint8List;
    } catch (_) {}
    return null;
  }
}
