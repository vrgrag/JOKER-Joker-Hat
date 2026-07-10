import 'package:flutter/material.dart';

import '../core/app_colors.dart';

// ============================================================
// GLASS PILL — shared button family for gray-mode screens
// ============================================================
// Two variants sit on top of the notification / offline artwork:
//   • [GlassPillPrimary] — bold gold-gradient action ("Retry",
//     "Accept"). Owns a soft glow + press-scale.
//   • [GlassPillGhost]   — matching outlined action ("Skip"), with
//     the SAME gradient family so it is unmistakably a button and
//     not a subdued text link (see gray_part_pitfalls.md §12).
//
// Both use `height: 1.0` and center cross-axis so the label sits
// mathematically centered on the pill (gray_part_pitfalls.md §13).
// ============================================================

class GlassPillPrimary extends StatefulWidget {
  const GlassPillPrimary({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.width,
    this.height = 54,
    this.fontSize = 18,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final double? width;
  final double height;
  final double fontSize;

  @override
  State<GlassPillPrimary> createState() => _GlassPillPrimaryState();
}

class _GlassPillPrimaryState extends State<GlassPillPrimary>
    with SingleTickerProviderStateMixin {
  double _scale = 1.0;
  late final AnimationController _glow;

  @override
  void initState() {
    super.initState();
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: AnimatedBuilder(
          animation: _glow,
          builder: (BuildContext context, Widget? child) {
            final double t = _glow.value;
            return Container(
              width: widget.width,
              height: widget.height,
              decoration: BoxDecoration(
                gradient: AppColors.goldButton,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.goldBright.withValues(alpha: 0.9),
                  width: 2,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.gold
                        .withValues(alpha: 0.35 + 0.35 * t),
                    blurRadius: 22 + 8 * t,
                    spreadRadius: 1,
                  ),
                  const BoxShadow(
                    color: Color(0x66000000),
                    offset: Offset(0, 4),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: child,
            );
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (widget.icon != null) ...<Widget>[
                Icon(
                  widget.icon,
                  size: widget.fontSize + 4,
                  color: AppColors.deepPurple,
                ),
                const SizedBox(width: 8),
              ],
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.deepPurple,
                  fontSize: widget.fontSize,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GlassPillGhost extends StatefulWidget {
  const GlassPillGhost({
    super.key,
    required this.label,
    required this.onTap,
    this.width,
    this.height = 50,
    this.fontSize = 16,
  });

  final String label;
  final VoidCallback onTap;
  final double? width;
  final double height;
  final double fontSize;

  @override
  State<GlassPillGhost> createState() => _GlassPillGhostState();
}

class _GlassPillGhostState extends State<GlassPillGhost> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.gold.withValues(alpha: 0.85),
              width: 2,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x66000000),
                offset: Offset(0, 3),
                blurRadius: 10,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.goldBright,
                  fontSize: widget.fontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
