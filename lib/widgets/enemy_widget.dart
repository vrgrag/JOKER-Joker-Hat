import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/assets.dart';
import '../game/entities.dart';

/// Renders a single [EnemyEntity]. Size grows slightly as it nears the hero
/// to fake depth, and it plays a quick "poof" (magic wave kill) or "smash"
/// (reached the hero) animation when dying.
class EnemyWidget extends StatelessWidget {
  const EnemyWidget({
    super.key,
    required this.enemy,
    required this.progress,
    required this.deathProgress,
    required this.baseSize,
  });

  final EnemyEntity enemy;
  final double progress;
  final double? deathProgress;
  final double baseSize;

  @override
  Widget build(BuildContext context) {
    final scale = 0.55 + progress * 0.7;
    double opacity = 1.0;
    double extraScale = 1.0;
    double rotation = 0.0;

    if (deathProgress != null) {
      if (enemy.reachedHero) {
        opacity = (1 - deathProgress!).clamp(0.0, 1.0);
        extraScale = 1 + deathProgress! * 0.6;
        rotation = deathProgress! * 0.6;
      } else {
        opacity = (1 - deathProgress!).clamp(0.0, 1.0);
        extraScale = 1 - deathProgress! * 0.5;
        rotation = deathProgress! * 1.6;
      }
    }

    final asset = enemy.type == EnemyType.imp ? AppAssets.enemyImp : AppAssets.enemyCrow;

    return IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: rotation,
          child: Transform.scale(
            scale: scale * extraScale,
            child: Container(
              width: baseSize,
              height: baseSize,
              decoration: deathProgress != null && enemy.reachedHero
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.danger.withValues(alpha: 0.55 * opacity),
                          blurRadius: 24,
                          spreadRadius: 6,
                        ),
                      ],
                    )
                  : null,
              child: Image.asset(asset, filterQuality: FilterQuality.high),
            ),
          ),
        ),
      ),
    );
  }
}
