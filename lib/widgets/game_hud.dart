import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/assets.dart';

class GameHud extends StatelessWidget {
  const GameHud({
    super.key,
    required this.score,
    required this.lives,
    required this.maxLives,
    required this.level,
    required this.combo,
    required this.onPause,
  });

  final int score;
  final int lives;
  final int maxLives;
  final int level;
  final int combo;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HudPill(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(AppAssets.luckyStar, width: 24, height: 24),
                const SizedBox(width: 6),
                Text('$score', style: _hudTextStyle),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _HudPill(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(maxLives, (i) {
                final filled = i < lives;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: Icon(
                    filled ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: filled ? AppColors.danger : Colors.white38,
                    size: 20,
                  ),
                );
              }),
            ),
          ),
          const Spacer(),
          if (combo >= 2)
            _HudPill(
              color: AppColors.magicPink.withValues(alpha: 0.28),
              borderColor: AppColors.magicPink,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.local_fire_department_rounded,
                      color: AppColors.magicPink, size: 18),
                  const SizedBox(width: 4),
                  Text('x$combo', style: _hudTextStyle.copyWith(color: Colors.white)),
                ],
              ),
            ),
          const SizedBox(width: 10),
          _HudPill(child: Text('Lv $level', style: _hudTextStyle)),
          const SizedBox(width: 10),
          _CircleButton(icon: Icons.pause_rounded, onTap: onPause),
        ],
      ),
    );
  }
}

const _hudTextStyle = TextStyle(
  color: AppColors.goldBright,
  fontWeight: FontWeight.w800,
  fontSize: 16,
);

class _HudPill extends StatelessWidget {
  const _HudPill({required this.child, this.color, this.borderColor});

  final Widget child;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color ?? Colors.black.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? AppColors.gold.withValues(alpha: 0.55)),
      ),
      child: child,
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.4),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
        ),
        child: Icon(icon, color: AppColors.goldBright, size: 22),
      ),
    );
  }
}
