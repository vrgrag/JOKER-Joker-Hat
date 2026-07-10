import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../cipher/stashed_bytes.dart';

// ============================================================
// UA FORGE — HTTP client wearing a real device User-Agent
// ============================================================
// Every outgoing request (portal POST, GCD refresh, push image fetch)
// as well as the WebView share ONE forged User-Agent that mimics the
// real device running a modern Chrome for Android. The default Dart
// UA would immediately flag the shell as automation.
//
// The Chrome / WebKit version fragments are decoded from
// `stashed_bytes.dart`; only the device-side portions (Android release,
// device model, build id) come from `device_info_plus` at runtime.
//
// GAME THEME CATEGORY: crash (no appid/appname suffix)
// The Joker Hat native game is a reaction / tap-to-guess arcade that
// falls under the "crash" family per .cursor/rules/gray_user_agent.mdc
// §2 — the identity suffix is NOT appended.
// ============================================================

class ForgedHttp extends http.BaseClient {
  ForgedHttp() : _inner = http.Client();

  final http.Client _inner;
  String _agent = 'Mozilla/5.0';

  /// The composed User-Agent — read only after [prime] returns.
  String get agent => _agent;

  /// Populates the User-Agent by combining a real device probe with
  /// the packed Chrome / WebKit fragments. Idempotent by design so
  /// re-calling from a hot reload is safe.
  Future<void> prime() async {
    final String chrome = _pickOr(revealChromeVersion(), '149.0.7735.189');
    final String webkit = _pickOr(revealWebkitVersion(), '537.36');

    try {
      final DeviceInfoPlugin lens = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo info = await lens.androidInfo;
        final String build = info.display.isNotEmpty ? info.display : info.id;
        _agent = 'Mozilla/5.0 (Linux; Android ${info.version.release}; '
            '${info.brand} ${info.model} Build/$build) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit';
      } else if (Platform.isIOS) {
        final IosDeviceInfo info = await lens.iosInfo;
        final String os = info.systemVersion.replaceAll('.', '_');
        _agent = 'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${info.systemVersion} Mobile/15E148 Safari/$webkit';
      }
    } catch (_) {
      _agent = 'Mozilla/5.0 (Linux; Android 15; SM-S931U Build/AP3A) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit';
    }
  }

  static String _pickOr(String value, String fallback) =>
      value.isNotEmpty ? value : fallback;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _agent);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

/// Shared client used by every gate service.
final ForgedHttp forgedHttp = ForgedHttp();
