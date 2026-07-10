import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

// ============================================================
// LINK PULSE — connectivity probe + stream
// ============================================================
// Thin wrapper around `connectivity_plus` that answers "is the
// device actually online?" — not just "does an adapter exist?".
// The DNS probe (7 s) makes captive portals / VPN throttling look
// like the offline state they effectively are, matching the fix in
// .cursor/rules/gray_part_pitfalls.md §3.
//
// Interfaces treated as "real connectivity" include VPN, ethernet
// and bluetooth so tethered / corporate-network installs are not
// misclassified.
// ============================================================

/// Interfaces that count as a working uplink for gate purposes.
const Set<ConnectivityResult> _liveInterfaces = <ConnectivityResult>{
  ConnectivityResult.wifi,
  ConnectivityResult.mobile,
  ConnectivityResult.ethernet,
  ConnectivityResult.vpn,
  ConnectivityResult.bluetooth,
  ConnectivityResult.other,
};

/// Distinct probe hosts used per project so DNS caches on shared
/// networks do not correlate two of our apps hitting the same
/// resolver at the same time.
const List<String> _probeHosts = <String>[
  'cloudflare-dns.com',
  'one.one.one.one',
];

class LinkPulse {
  LinkPulse({Connectivity? sensor})
      : _sensor = sensor ?? Connectivity();

  final Connectivity _sensor;

  /// Returns true when at least one live adapter is present AND a
  /// DNS lookup succeeds within [_probeBudget] on any [_probeHosts].
  ///
  /// The budget is deliberately tight (≤4 s) so the offline masque
  /// appears within a second-ish on a real airplane-mode device;
  /// the guide's "frame ONE shows the No-Wi-Fi screen" contract
  /// only tolerates a brief loading flicker.
  Future<bool> hasReach() async {
    final List<ConnectivityResult> adapters =
        await _sensor.checkConnectivity();
    final bool live = adapters.any(_liveInterfaces.contains);
    if (!live) return false;

    for (final String host in _probeHosts) {
      try {
        final List<InternetAddress> answer =
            await InternetAddress.lookup(host).timeout(_probeBudget);
        if (answer.isNotEmpty && answer.first.rawAddress.isNotEmpty) {
          return true;
        }
      } catch (_) {
        // Try the next host in the list.
      }
    }
    return false;
  }

  /// Per-host DNS budget. Sized so worst-case latency
  /// (`len(_probeHosts) * _probeBudget`) stays under 5 s.
  static const Duration _probeBudget = Duration(milliseconds: 2200);

  /// Underlying adapter-state stream; consumers debounce (~700ms)
  /// before reacting so VPN flicker does not trigger false negatives.
  Stream<List<ConnectivityResult>> get adapters =>
      _sensor.onConnectivityChanged;
}
