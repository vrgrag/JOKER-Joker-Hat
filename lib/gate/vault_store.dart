import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/runtime_face.dart';

// ============================================================
// VAULT STORE — persistence layer for gate state
// ============================================================
// The vault owns THREE distinct concerns and keeps them in the
// right storage:
//   • plain flags / counters → SharedPreferences (fast, sync-read)
//   • cached content URL     → FlutterSecureStorage (encrypted)
//   • pending push URL       → FlutterSecureStorage (one-time)
//
// All key strings are opaque per-project tokens so a `getprefs`
// dump does not reveal the flow. Do not include words like
// "webview", "gate", "url" in the raw keys.
// ============================================================

class VaultStore {
  VaultStore({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  // Opaque, project-unique key names. Change on every fork.
  static const String _kFace = 'jhat_face_v2';
  static const String _kCachedDest = 'jhat_dst_blob';
  static const String _kDestExpiry = 'jhat_dst_exp';
  static const String _kNotifyCooldownUntil = 'jhat_ntf_hold';
  static const String _kNotifyGranted = 'jhat_ntf_ok';
  static const String _kNotifyOsBlocked = 'jhat_ntf_os_no';
  static const String _kPendingDest = 'jhat_pending_blob';

  late final SharedPreferences _fast;
  final FlutterSecureStorage _secure;

  Future<void> hydrate() async {
    _fast = await SharedPreferences.getInstance();
  }

  // ── Runtime face ──
  RuntimeFace readFace() => RuntimeFace.decode(_fast.getString(_kFace));

  Future<void> writeFace(RuntimeFace face) =>
      _fast.setString(_kFace, face.encode());

  // ── Cached content destination (secure) ──
  Future<String?> readCachedDestination() => _secure.read(key: _kCachedDest);

  Future<void> writeCachedDestination(String url) =>
      _secure.write(key: _kCachedDest, value: url);

  // ── Destination expiry (unix seconds) ──
  int? readDestExpiry() => _fast.getInt(_kDestExpiry);

  Future<void> writeDestExpiry(int epochSeconds) =>
      _fast.setInt(_kDestExpiry, epochSeconds);

  bool isDestStale() {
    final int? until = readDestExpiry();
    if (until == null) return true;
    return _nowSeconds() >= until;
  }

  // ── Notification permission state ──
  bool isNotifyGranted() => _fast.getBool(_kNotifyGranted) ?? false;

  Future<void> writeNotifyGranted(bool value) =>
      _fast.setBool(_kNotifyGranted, value);

  /// True once the OS-level dialog was denied; Android will refuse to
  /// show it again, so the promo screen must stop reappearing.
  bool isNotifyOsBlocked() => _fast.getBool(_kNotifyOsBlocked) ?? false;

  Future<void> writeNotifyOsBlocked() =>
      _fast.setBool(_kNotifyOsBlocked, true);

  int? readNotifyCooldown() => _fast.getInt(_kNotifyCooldownUntil);

  Future<void> writeNotifyCooldown(int epochSeconds) =>
      _fast.setInt(_kNotifyCooldownUntil, epochSeconds);

  /// Decides whether to show the push-invite promo before the WebView.
  bool shouldOfferNotify() {
    if (isNotifyGranted()) return false;
    if (isNotifyOsBlocked()) return false;
    final int? until = readNotifyCooldown();
    if (until == null) return true;
    return _nowSeconds() >= until;
  }

  // ── One-time push destination (secure) ──
  Future<void> stashPendingDestination(String? url) async {
    if (url == null) {
      await _secure.delete(key: _kPendingDest);
    } else {
      await _secure.write(key: _kPendingDest, value: url);
    }
  }

  Future<String?> claimPendingDestination() async {
    final String? url = await _secure.read(key: _kPendingDest);
    if (url != null) await _secure.delete(key: _kPendingDest);
    return url;
  }

  static int _nowSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
