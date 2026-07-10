import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../cipher/stashed_bytes.dart';
import '../config/appspec.dart';
import 'ua_forge.dart';

// ============================================================
// ATTRIBUTION LENS — AppsFlyer install + deep-link folding
// ============================================================
// Fires the AppsFlyer SDK, awaits three attribution callbacks
// (install conversion, app-open, deep link) and folds their payloads
// into the merged portal body per the config request contract.
//
// If the manager has not yet issued the AppsFlyer dev key the lens
// short-circuits both awaits with an empty map so the shell does not
// stall for the full 30 s timeout every launch.
//
// Organic false-positive guard: when the first-shot payload reports
// `af_status == "Organic"` we sleep [AppSpec.organicRetryDelay] and
// re-query via the GCD endpoint to catch the actual attribution — a
// well-documented AppsFlyer bug on cold Android installs.
// ============================================================

class AttributionLens {
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installBody;
  Map<String, dynamic>? _deepLinkBody;
  Map<String, dynamic>? _appOpenBody;

  final Completer<Map<String, dynamic>> _installLatch =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkLatch = Completer<void>();

  bool _launched = false;

  /// Boots the SDK and wires callbacks. Safe to call once.
  Future<void> spinUp() async {
    if (_launched) return;
    _launched = true;

    final String devKey = AppSpec.attributionKey;
    if (devKey.isEmpty) {
      _settleInstall(<String, dynamic>{});
      _settleDeepLink();
      return;
    }

    final AppsFlyerOptions opts = AppsFlyerOptions(
      afDevKey: devKey,
      appId: AppSpec.iosStoreDigits,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(opts);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic res) async {
      final Map<String, dynamic> payload = _flatten(res);
      final String? status = payload['af_status']?.toString();
      if (status == 'Organic') {
        await Future<void>.delayed(
          Duration(seconds: AppSpec.organicRetryDelay),
        );
        final Map<String, dynamic>? refreshed = await _refreshViaGcd();
        _installBody = refreshed ?? payload;
      } else {
        _installBody = payload;
      }
      _settleInstall(_installBody ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic res) {
      _appOpenBody = _flatten(res);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkBody = Map<String, dynamic>.from(click);
      }
      _settleDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _settleInstall(<String, dynamic>{});
      _settleDeepLink();
    }
  }

  /// Waits up to [seconds] for the install conversion payload.
  Future<Map<String, dynamic>> awaitInstall({int seconds = 30}) {
    return _installLatch.future.timeout(
      Duration(seconds: seconds),
      onTimeout: () => <String, dynamic>{},
    );
  }

  /// Waits up to 5 s for the deep-link callback.
  Future<void> awaitDeepLink() {
    return _deepLinkLatch.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  Future<String?> devicePseudoId() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Assembles the flat portal body per the request contract.
  ///
  /// Merge order:
  ///   1. install conversion data (all keys as-is)
  ///   2. deep-link payload      (`putIfAbsent`)
  ///   3. app-open attribution   (`putIfAbsent`)
  ///   4. device-side fields     (overwrite last)
  ///
  /// Device-side fields intentionally omit `push_token` and
  /// `firebase_project_id` when their values are empty — the backend
  /// distinguishes "no token yet" from "empty string" and mis-routes
  /// otherwise.
  Future<Map<String, dynamic>> buildPortalBody({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installBody != null) body.addAll(_installBody!);
    _deepLinkBody?.forEach(
      (String k, dynamic v) => body.putIfAbsent(k, () => v),
    );
    _appOpenBody?.forEach(
      (String k, dynamic v) => body.putIfAbsent(k, () => v),
    );

    body['af_id'] = await devicePseudoId() ?? '';
    body['bundle_id'] = AppSpec.bundleKey;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = AppSpec.storeKey;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String project = AppSpec.messagingProject;
    if (project.isNotEmpty) {
      body['firebase_project_id'] = project;
    }

    if (kDebugMode) {
      debugPrint('[AttributionLens] portal body: ${jsonEncode(body)}');
    }
    return body;
  }

  Future<Map<String, dynamic>?> _refreshViaGcd() async {
    try {
      final String? deviceId = await devicePseudoId();
      if (deviceId == null) return null;
      final String appId =
          Platform.isIOS ? AppSpec.iosStoreDigits : AppSpec.bundleKey;
      final String url = buildGcdRetryUrl(appId, deviceId);
      if (url.isEmpty) return null;

      final dynamic response = await forgedHttp.get(
        Uri.parse(url),
        headers: <String, String>{
          'authorization': 'Bearer ${AppSpec.attributionKey}',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _settleInstall(Map<String, dynamic> data) {
    if (!_installLatch.isCompleted) _installLatch.complete(data);
  }

  void _settleDeepLink() {
    if (!_deepLinkLatch.isCompleted) _deepLinkLatch.complete();
  }

  static Map<String, dynamic> _flatten(dynamic res) {
    if (res is! Map) return <String, dynamic>{};
    final dynamic inner = res['payload'] ?? res['data'] ?? res;
    if (inner is Map) {
      return inner.map(
        (dynamic k, dynamic v) =>
            MapEntry<String, dynamic>(k.toString(), v),
      );
    }
    return <String, dynamic>{};
  }
}
