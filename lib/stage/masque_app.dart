import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/appspec.dart';
import '../core/app_colors.dart';
import '../gate/attribution_lens.dart';
import '../gate/beacon_hub.dart';
import '../gate/link_pulse.dart';
import '../gate/portal_relay.dart';
import '../gate/vault_store.dart';
import 'router_gate.dart';

// ============================================================
// MASQUE APP — root MaterialApp; holds the long-lived gate stack
// ============================================================
// Owns one instance of every gate service and hands them to the
// router. Title is sourced from AppSpec so a re-brand is a single
// edit in config/appspec.dart.
// ============================================================

class MasqueApp extends StatelessWidget {
  const MasqueApp({
    super.key,
    required this.vault,
    required this.linkPulse,
    required this.attribution,
    required this.portal,
    required this.beacon,
  });

  final VaultStore vault;
  final LinkPulse linkPulse;
  final AttributionLens attribution;
  final PortalRelay portal;
  final BeaconHub beacon;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.deepPurple,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: MaterialApp(
        title: AppSpec.humanName,
        debugShowCheckedModeBanner: false,
        locale: const Locale('en'),
        supportedLocales: const <Locale>[Locale('en')],
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: AppColors.gold,
          scaffoldBackgroundColor: AppColors.deepPurple,
          brightness: Brightness.dark,
        ),
        home: RouterGate(
          vault: vault,
          linkPulse: linkPulse,
          attribution: attribution,
          portal: portal,
          beacon: beacon,
        ),
      ),
    );
  }
}
