import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bridge/insight.dart';
import 'gate/attribution_lens.dart';
import 'gate/beacon_hub.dart';
import 'gate/link_pulse.dart';
import 'gate/portal_relay.dart';
import 'gate/ua_forge.dart';
import 'gate/vault_store.dart';
import 'stage/masque_app.dart';

// ============================================================
// main.dart — Joker Hat bootstrap
// ============================================================
// Wiring order (do NOT reorder without re-reading the gray-flow guide):
//   1. WidgetsFlutterBinding — required before any plugin call.
//   2. Firebase + AppCheck   — wrapped in try/catch so a missing
//      google-services.json never blocks startup. Gate falls back
//      to the native game path in that case.
//   3. Orientation whitelist — all four are enabled so the loading,
//      no-wifi, notify-offer and portal screens rotate freely. The
//      native game re-locks to portrait inside RouterGate._goCarnival.
//   4. Status bar transparent + light icons for edge-to-edge art.
//   5. `forgedHttp.prime()` — builds the real-device User-Agent used
//      by the portal POST AND the WebView (single source of truth).
//   6. `VaultStore.hydrate()` — pulls SharedPreferences into memory so
//      RouterGate.build() can decide the route synchronously on the
//      very first frame (no async await = no blank splash flicker).
//   7. Gate services constructed but not booted here; BeaconHub /
//      AttributionLens are armed by RouterGate once the UI is up.
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase + App Check are optional until credentials land; a
  // failure here must never block startup (gate degrades to native).
  try {
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (_) {}

  // Loading + WebView need every orientation; the game re-locks to
  // portrait once RouterGate routes into carnival mode.
  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  // Forge the User-Agent BEFORE any gate service is created — the
  // PortalRelay picks up the primed value on its first HTTP call.
  await forgedHttp.prime();

  final VaultStore vault = VaultStore();
  await vault.hydrate();

  final LinkPulse linkPulse = LinkPulse();
  final AttributionLens attribution = AttributionLens();
  final PortalRelay portal = PortalRelay(vault);
  final BeaconHub beacon = BeaconHub(vault);

  // Wrap the app root in Clarity so session replay covers every
  // native screen (loading, notify offer, offline, portal shell,
  // native game). The WebView DOM is opaque to replay — the JS
  // probe in PortalMasque feeds custom events for that funnel.
  runApp(ClarityWidget(
    clarityConfig: Insight.config,
    app: MasqueApp(
      vault: vault,
      linkPulse: linkPulse,
      attribution: attribution,
      portal: portal,
      beacon: beacon,
    ),
  ));
}
