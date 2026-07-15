import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bridge/insight.dart';
import '../core/app_colors.dart';
import '../core/assets.dart';
import '../gate/attribution_lens.dart';
import '../gate/beacon_hub.dart';
import '../gate/link_pulse.dart';
import '../gate/portal_relay.dart';
import '../gate/vault_store.dart';
import '../masque/notify_offer_masque.dart';
import '../masque/offline_masque.dart';
import '../masque/portal_masque.dart';
import '../models/portal_reply.dart';
import '../models/runtime_face.dart';
import '../screens/home_screen.dart';
import '../services/prefs_service.dart';

// ============================================================
// ROUTER GATE — loading screen + gray/native decision engine
// ============================================================
// The single startup screen. Paints the loading artwork with a
// progress bar + animated "Loading..." caption while it resolves
// attribution and queries the portal, then routes to either:
//   • PortalMasque      — WebView (gray content), possibly via
//                         NotifyOfferMasque first
//   • OfflineMasque     — retry pipeline on offline first-launch
//   • Native HomeScreen — Joker Hat game (white content / reviewer)
//
// State-machine mirror of android_gray_guide.md §"Gray Flow State
// Machine". Do NOT weaken _firstLaunch() / _resumePortal() /
// _goCarnival() branches — the tree is intentionally strict.
//
// [FIRST-LAUNCH UX INVARIANT — do not weaken]
// If the device is offline on the FIRST launch (OneLink install
// with Wi-Fi disabled), _firstLaunch() short-circuits into
// _spawnOffline() BEFORE spinning the attribution SDK. User sees
// the No-Wi-Fi masque on frame 1; Retry rebuilds a fresh RouterGate
// from scratch. This is required by the TZ + guide §"First-Launch
// UX Contract".
// ============================================================

class RouterGate extends StatefulWidget {
  const RouterGate({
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
  State<RouterGate> createState() => _RouterGateState();
}

class _RouterGateState extends State<RouterGate>
    with SingleTickerProviderStateMixin {
  double _progress = 0.05;
  bool _routed = false;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    Insight.screen('loading');
    widget.beacon.onTokenRefreshed = _repostOnTokenRefresh;
    _drive();
  }

  @override
  void dispose() {
    widget.beacon.onTokenRefreshed = null;
    _dots.dispose();
    super.dispose();
  }

  void _lift(double value) {
    if (mounted) setState(() => _progress = value);
  }

  Future<void> _drive() async {
    // Boot push subsystem first — a cold-start tap must have stashed
    // its URL before we consult the vault for a pending link.
    await widget.beacon.arm();
    _lift(0.18);

    switch (widget.vault.readFace()) {
      case RuntimeFace.carnival:
        await _goCarnival(startAt: 0.4);
        break;
      case RuntimeFace.portal:
        await _resumePortal();
        break;
      case RuntimeFace.pending:
        await _firstLaunch();
        break;
    }
  }

  Future<void> _firstLaunch() async {
    if (!await widget.linkPulse.hasReach()) {
      _spawnOffline();
      return;
    }
    _lift(0.4);

    await widget.attribution.spinUp();
    await Future.wait<void>(<Future<void>>[
      widget.attribution.awaitInstall(),
      widget.attribution.awaitDeepLink(),
    ]);
    _lift(0.7);

    final PortalReply reply = await _askPortal();
    if (reply.granted && reply.hasDestination) {
      await widget.vault.writeFace(RuntimeFace.portal);
      _lift(1.0);
      await _settleFrame();
      _spawnPortal(reply.destination!);
    } else {
      await widget.vault.writeFace(RuntimeFace.carnival);
      await _goCarnival(startAt: 0.85);
    }
  }

  Future<void> _resumePortal() async {
    if (!await widget.linkPulse.hasReach()) {
      _lift(1.0);
      _spawnOffline();
      return;
    }
    _lift(0.4);

    // A pending push destination outranks any cached / fresh URL.
    final String? pending = await widget.vault.claimPendingDestination();
    if (pending != null) {
      Insight.event('route_push_link');
      _lift(1.0);
      await _settleFrame();
      _spawnPortal(pending);
      return;
    }

    final String? cached = await widget.vault.readCachedDestination();

    await widget.attribution.spinUp();
    await Future.wait<void>(<Future<void>>[
      widget.attribution.awaitInstall(seconds: 10),
      widget.attribution.awaitDeepLink(),
    ]);
    _lift(0.7);

    final PortalReply reply = await _askPortal();
    _lift(1.0);
    await _settleFrame();

    if (reply.granted && reply.hasDestination) {
      _spawnPortal(reply.destination!);
    } else if (cached != null) {
      Insight.event('route_cached_link');
      _spawnPortal(cached);
    } else {
      _spawnOffline();
    }
  }

  Future<PortalReply> _askPortal() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body =
        await widget.attribution.buildPortalBody(
      locale: locale,
      pushToken: widget.beacon.token,
    );
    // Once we have af_id, group the Clarity session by the acquired
    // user + attach the attribution slice so the dashboard can filter
    // per media source / campaign / status.
    Insight.identify(
      body['af_id']?.toString(),
      tags: <String, String>{
        'af_status': body['af_status']?.toString() ?? '',
        'media_source': body['media_source']?.toString() ?? '',
        'campaign': body['campaign']?.toString() ?? '',
        'os': body['os']?.toString() ?? '',
        'locale': body['locale']?.toString() ?? '',
      },
    );
    return widget.portal.query(body);
  }

  void _repostOnTokenRefresh(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body =
        await widget.attribution.buildPortalBody(
      locale: locale,
      pushToken: token,
    );
    await widget.portal.query(body);
  }

  Future<void> _settleFrame() =>
      Future<void>.delayed(const Duration(milliseconds: 350));

  // ─────────────────────────────────────────────────────────
  // Routing
  // ─────────────────────────────────────────────────────────

  Future<void> _goCarnival({required double startAt}) async {
    Insight.tag('run_mode', 'native');
    Insight.event('route_native');
    _lift(startAt);

    // Warm the native game caches (prefs + image assets) BEFORE we
    // navigate, so the home screen never renders half-loaded.
    await PrefsService.instance();
    await _warmupCarnivalArt();

    // Native game is portrait-only.
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    _lift(1.0);
    await _settleFrame();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (BuildContext ctx, Animation<double> _,
                Animation<double> secondary) =>
            const HomeScreen(),
        transitionsBuilder: (BuildContext ctx, Animation<double> anim,
                Animation<double> secondary, Widget child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  Future<void> _warmupCarnivalArt() async {
    for (final String path in AppAssets.precacheList) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {}
    }
  }

  void _spawnPortal(String url) {
    if (_routed || !mounted) return;
    _routed = true;
    Insight.tag('run_mode', 'web');
    Insight.event('route_web');
    if (widget.vault.shouldOfferNotify()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => NotifyOfferMasque(
            vault: widget.vault,
            beacon: widget.beacon,
            linkPulse: widget.linkPulse,
            contentUrl: url,
          ),
        ),
      );
    } else {
      // Returning user path: no promo will be shown, so classify the
      // permission state now — otherwise `notif_permission` stays
      // blank in the dashboard for these sessions.
      Insight.tag(
        'notif_permission',
        widget.vault.isNotifyGranted()
            ? 'granted'
            : widget.vault.isNotifyOsBlocked()
                ? 'os_denied'
                : 'snoozed',
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PortalMasque(
            destination: url,
            vault: widget.vault,
            beacon: widget.beacon,
            linkPulse: widget.linkPulse,
          ),
        ),
      );
    }
  }

  void _spawnOffline() {
    if (_routed || !mounted) return;
    _routed = true;
    Insight.event('route_offline');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineMasque(
          rebuildOnRetry: (_) => RouterGate(
            vault: widget.vault,
            linkPulse: widget.linkPulse,
            attribution: widget.attribution,
            portal: widget.portal,
            beacon: widget.beacon,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;
    final String bg = landscape
        ? AppAssets.loadingHorizontal
        : AppAssets.loadingVertical;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.deepPurple,
        body: IgnorePointer(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(bg, fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0x00000000), Color(0xB3000000)],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    landscape ? mq.size.width * 0.18 : 34,
                    0,
                    landscape ? mq.size.width * 0.18 : 34,
                    landscape ? mq.size.height * 0.10 : 48,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      AnimatedBuilder(
                        animation: _dots,
                        builder: (BuildContext context, _) {
                          final int n = (_dots.value * 4).floor() % 4;
                          return Text(
                            'Loading${'.' * n}',
                            style: const TextStyle(
                              color: AppColors.goldBright,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                              shadows: <Shadow>[
                                Shadow(
                                  color: Colors.black87,
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      _ProgressTrack(value: _progress),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressTrack extends StatelessWidget {
  const _ProgressTrack({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        return Container(
          height: 18,
          decoration: BoxDecoration(
            color: const Color(0x66000000),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: AppColors.gold.withValues(alpha: 0.85),
              width: 2,
            ),
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              width: c.maxWidth * value.clamp(0.0, 1.0),
              decoration: BoxDecoration(
                gradient: AppColors.goldButton,
                borderRadius: BorderRadius.circular(9),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.gold.withValues(alpha: 0.5),
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
