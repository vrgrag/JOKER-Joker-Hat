import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/assets.dart';

/// One golden pedestal on the royal stage. Purely presentational — all
/// timing/progress values are pre-computed by [GameScreen] from the
/// authoritative [GameController] clock so this widget stays a simple,
/// stateless function of its inputs.
class PedestalWidget extends StatelessWidget {
  const PedestalWidget({
    super.key,
    required this.size,
    required this.isGlowing,
    required this.glowPulse,
    required this.showHat,
    required this.hatPop,
    required this.waveProgress,
    required this.isMagicWave,
    required this.missProgress,
    required this.onTap,
  });

  final double size;
  final bool isGlowing;
  final double glowPulse;
  final bool showHat;
  final double hatPop;
  final double? waveProgress;
  final bool isMagicWave;
  final double? missProgress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final width = size;
    final height = size * 1.3;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: height * 1.55,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            // Wave ring (drawn behind, expands past the pedestal bounds).
            if (waveProgress != null)
              Positioned(
                bottom: height * 0.55,
                child: _WaveRing(
                  progress: waveProgress!,
                  isMagic: isMagicWave,
                  maxRadius: width * 1.8,
                ),
              ),
            // Pedestal body.
            Positioned(
              bottom: 0,
              child: CustomPaint(
                size: Size(width, height),
                painter: _PedestalPainter(missGlow: missProgress),
              ),
            ),
            // Glow above the disc, while this pedestal is the current target.
            if (isGlowing)
              Positioned(
                bottom: height * 0.72,
                child: IgnorePointer(
                  child: Container(
                    width: width * (0.75 + glowPulse * 0.35),
                    height: width * (0.75 + glowPulse * 0.35),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.goldBright.withValues(alpha: 0.95),
                          AppColors.gold.withValues(alpha: 0.55),
                          AppColors.gold.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            // The hat itself, once revealed on this pedestal.
            if (showHat)
              Positioned(
                bottom: height * 0.58,
                child: Transform.scale(
                  scale: hatPop,
                  child: IgnorePointer(
                    child: Image.asset(
                      AppAssets.hat,
                      width: width * 0.95,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WaveRing extends StatelessWidget {
  const _WaveRing({required this.progress, required this.isMagic, required this.maxRadius});

  final double progress;
  final bool isMagic;
  final double maxRadius;

  @override
  Widget build(BuildContext context) {
    final diameter = maxRadius * (0.2 + progress * 1.4);
    final opacity = (1 - progress).clamp(0.0, 1.0);
    final color = isMagic ? AppColors.magicPink : AppColors.skyCyan;
    return IgnorePointer(
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: color.withValues(alpha: opacity),
            width: 4 * (1 - progress * 0.6),
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: opacity * 0.6),
              blurRadius: 16,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }
}

class _PedestalPainter extends CustomPainter {
  _PedestalPainter({this.missGlow});

  final double? missGlow;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final topWidth = w * 0.6;
    final bodyTop = h * 0.28;

    final trapezoid = Path()
      ..moveTo((w - topWidth) / 2, bodyTop)
      ..lineTo((w + topWidth) / 2, bodyTop)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    final bodyGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.royalPurple, AppColors.deepPurple],
    );
    canvas.drawPath(
      trapezoid,
      Paint()..shader = bodyGradient.createShader(Rect.fromLTWH(0, bodyTop, w, h - bodyTop)),
    );
    canvas.drawPath(
      trapezoid,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.045
        ..color = AppColors.gold,
    );

    // Decorative center gem on the front face.
    final gemCenter = Offset(w / 2, bodyTop + (h - bodyTop) * 0.42);
    final gemRadius = w * 0.09;
    canvas.drawCircle(
      gemCenter,
      gemRadius,
      Paint()
        ..shader = RadialGradient(colors: [AppColors.skyCyan, AppColors.royalPurple])
            .createShader(Rect.fromCircle(center: gemCenter, radius: gemRadius)),
    );
    canvas.drawCircle(
      gemCenter,
      gemRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.gold,
    );

    // Top disc where the glow / hat appear.
    final discRect = Rect.fromCenter(center: Offset(w / 2, bodyTop), width: topWidth, height: h * 0.16);
    final discColor = missGlow != null
        ? Color.lerp(AppColors.deepPurple, AppColors.danger, (1 - missGlow!) * 0.8)!
        : AppColors.deepPurple;
    canvas.drawOval(
      discRect,
      Paint()
        ..shader = RadialGradient(colors: [AppColors.stageNavy, discColor])
            .createShader(discRect),
    );
    canvas.drawOval(
      discRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.05
        ..color = missGlow != null ? AppColors.danger : AppColors.gold,
    );
  }

  @override
  bool shouldRepaint(covariant _PedestalPainter oldDelegate) =>
      oldDelegate.missGlow != missGlow;
}

/// Convenience wrapper computing a gentle sine pulse (0..1) from a running
/// clock, reused by the pedestal glow.
double sinePulse(double nowMs, {double periodMs = 260}) =>
    0.5 + 0.5 * math.sin(nowMs / periodMs * math.pi);
