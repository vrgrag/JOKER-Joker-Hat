import 'package:flutter/material.dart';

import '../bridge/insight.dart';
import '../config/appspec.dart';
import '../core/app_colors.dart';
import '../core/assets.dart';
import '../gate/beacon_hub.dart';
import '../gate/link_pulse.dart';
import '../gate/vault_store.dart';
import 'glass_pill.dart';
import 'portal_masque.dart';

// ============================================================
// NOTIFY OFFER MASQUE — push opt-in promo before the WebView
// ============================================================
// Painted on the project's notification artwork with two buttons
// (Accept + Skip). Either choice arms a cooldown and forwards to
// [PortalMasque] so the flow never blocks on the promo.
//
// PORTRAIT layout:
//   • Full-width Accept + Skip stacked, safe-area respected.
//
// LANDSCAPE layout (per user brief):
//   • NO SafeArea horizontal padding — buttons are HORIZONTALLY
//     centered across the raw screen width so the artwork's fixed
//     hero composition (which sits center-of-screen, not center-of-
//     safe-area) stays visually aligned with the actions.
//   • Buttons anchored to bottom, side-by-side to save vertical
//     space against the camera notch.
// ============================================================

class NotifyOfferMasque extends StatefulWidget {
  const NotifyOfferMasque({
    super.key,
    required this.vault,
    required this.beacon,
    required this.linkPulse,
    required this.contentUrl,
  });

  final VaultStore vault;
  final BeaconHub beacon;
  final LinkPulse linkPulse;
  final String contentUrl;

  @override
  State<NotifyOfferMasque> createState() => _NotifyOfferMasqueState();
}

class _NotifyOfferMasqueState extends State<NotifyOfferMasque> {
  @override
  void initState() {
    super.initState();
    Insight.screen('push_invite');
  }

  Future<void> _accept(BuildContext context) async {
    Insight.event('push_invite_accept');
    final bool granted = await widget.beacon.askForConsent();
    Insight.tag('notif_permission', granted ? 'granted' : 'denied');
    Insight.event(granted ? 'push_granted' : 'push_denied');
    if (!granted) {
      await widget.vault.writeNotifyCooldown(_cooldownEnd());
    }
    if (context.mounted) _forward(context);
  }

  Future<void> _skip(BuildContext context) async {
    Insight.event('push_invite_skip');
    Insight.tag('notif_permission', 'skipped');
    await widget.vault.writeNotifyCooldown(_cooldownEnd());
    if (context.mounted) _forward(context);
  }

  int _cooldownEnd() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      AppSpec.notifyCooldownSeconds;

  void _forward(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PortalMasque(
          destination: widget.contentUrl,
          vault: widget.vault,
          beacon: widget.beacon,
          linkPulse: widget.linkPulse,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final Size size = mq.size;
    final bool landscape = mq.orientation == Orientation.landscape;
    final String bg = landscape
        ? AppAssets.notifyHorizontal
        : AppAssets.notifyVertical;

    return Scaffold(
      backgroundColor: AppColors.deepPurple,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
          ),
          // Bottom vignette guarantees button contrast on any artwork.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0x00000000), Color(0xB3000000)],
              ),
            ),
          ),
          if (landscape)
            _LandscapeButtons(
              size: size,
              onAccept: () => _accept(context),
              onSkip: () => _skip(context),
            )
          else
            _PortraitButtons(
              size: size,
              onAccept: () => _accept(context),
              onSkip: () => _skip(context),
            ),
        ],
      ),
    );
  }
}

class _PortraitButtons extends StatelessWidget {
  const _PortraitButtons({
    required this.size,
    required this.onAccept,
    required this.onSkip,
  });

  final Size size;
  final VoidCallback onAccept;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    // Portrait respects safe-area so text buttons do not sit on
    // gesture bars / rounded corners.
    return SafeArea(
      minimum: EdgeInsets.only(bottom: size.height * 0.055),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: size.width * 0.09),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              GlassPillPrimary(
                label: 'Accept',
                icon: Icons.notifications_active_rounded,
                width: double.infinity,
                onTap: onAccept,
              ),
              const SizedBox(height: 14),
              GlassPillGhost(
                label: 'Skip',
                width: double.infinity,
                onTap: onSkip,
              ),
              SizedBox(height: size.height * 0.01),
            ],
          ),
        ),
      ),
    );
  }
}

class _LandscapeButtons extends StatelessWidget {
  const _LandscapeButtons({
    required this.size,
    required this.onAccept,
    required this.onSkip,
  });

  final Size size;
  final VoidCallback onAccept;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    // Landscape intentionally does NOT wrap in SafeArea — the
    // artwork is designed with the buttons horizontally centered
    // across the RAW screen. A left camera cutout would otherwise
    // push the pair off-axis relative to the hero illustration.
    // See user brief §"Horizontal notifications / no-wifi safe zone".
    final double buttonWidth = (size.width * 0.30).clamp(200.0, 340.0);
    return Positioned(
      left: 0,
      right: 0,
      bottom: size.height * 0.08,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            GlassPillPrimary(
              label: 'Accept',
              icon: Icons.notifications_active_rounded,
              width: buttonWidth,
              height: 50,
              fontSize: 16,
              onTap: onAccept,
            ),
            const SizedBox(width: 18),
            GlassPillGhost(
              label: 'Skip',
              width: buttonWidth,
              height: 50,
              fontSize: 15,
              onTap: onSkip,
            ),
          ],
        ),
      ),
    );
  }
}
