import 'package:flutter/material.dart';

import '../bridge/insight.dart';
import '../core/app_colors.dart';
import '../core/assets.dart';
import 'glass_pill.dart';

// ============================================================
// OFFLINE MASQUE — "no internet" screen (orientation-aware)
// ============================================================
// Painted on top of the project's dedicated no-wifi artwork with a
// Retry pill anchored at the bottom. Retry rebuilds whichever route
// the caller supplies through [rebuildOnRetry] — the router hands it
// a fresh RouterGate, the WebView hands it a fresh PortalMasque at
// the last known URL.
//
// Layout rules (matching gray_part_pitfalls.md §18):
//   • Portrait — button ≈ 70 % of width, ~7 % of height off bottom.
//   • Landscape — button ≈ 35 % of width, ~10 % off bottom, capped
//     so it never overlaps the artwork's illustration.
// ============================================================

class OfflineMasque extends StatefulWidget {
  const OfflineMasque({super.key, required this.rebuildOnRetry});

  final WidgetBuilder rebuildOnRetry;

  @override
  State<OfflineMasque> createState() => _OfflineMasqueState();
}

class _OfflineMasqueState extends State<OfflineMasque> {
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    Insight.screen('offline');
  }

  Future<void> _retry() async {
    if (_pending) return;
    Insight.event('offline_retry');
    setState(() => _pending = true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.rebuildOnRetry),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;
    final Size size = mq.size;
    final String bg = landscape
        ? AppAssets.noWifiHorizontal
        : AppAssets.noWifiVertical;

    final double buttonWidth = landscape
        ? size.width * 0.35
        : (size.width * 0.72).clamp(220.0, 420.0);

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
          // Bottom vignette so the Retry pill has contrast on any art.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(0, 0.05),
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0x00000000), Color(0xB3000000)],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: size.height * (landscape ? 0.10 : 0.07),
            child: Center(
              child: _pending
                  ? const SizedBox(
                      width: 38,
                      height: 38,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.goldBright,
                        ),
                      ),
                    )
                  : GlassPillPrimary(
                      label: 'Retry',
                      icon: Icons.refresh_rounded,
                      width: buttonWidth,
                      onTap: _retry,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
