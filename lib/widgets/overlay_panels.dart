import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/assets.dart';
import 'fancy_button.dart';

class DimBackdrop extends StatelessWidget {
  const DimBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.68),
      alignment: Alignment.center,
      child: child,
    );
  }
}

class OverlayCard extends StatelessWidget {
  const OverlayCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
      decoration: BoxDecoration(
        color: AppColors.royalPurple,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.gold, width: 2.2),
        boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class PauseOverlay extends StatelessWidget {
  const PauseOverlay({
    super.key,
    required this.onResume,
    required this.onRestart,
    required this.onHome,
  });

  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return DimBackdrop(
      child: OverlayCard(
        children: [
          Image.asset(AppAssets.hat, height: 64),
          const SizedBox(height: 8),
          const Text(
            'Paused',
            style: TextStyle(color: AppColors.goldBright, fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 22),
          FancyButton(label: 'Resume', icon: Icons.play_arrow_rounded, onPressed: onResume, width: 220),
          const SizedBox(height: 12),
          FancyButton(label: 'Restart', filled: false, onPressed: onRestart, width: 220, fontSize: 18),
          const SizedBox(height: 12),
          FancyButton(label: 'Home', filled: false, onPressed: onHome, width: 220, fontSize: 18),
        ],
      ),
    );
  }
}

class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({
    super.key,
    required this.score,
    required this.bestScore,
    required this.isNewBest,
    required this.onRestart,
    required this.onHome,
  });

  final int score;
  final int bestScore;
  final bool isNewBest;
  final VoidCallback onRestart;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return DimBackdrop(
      child: OverlayCard(
        children: [
          Icon(Icons.auto_awesome_rounded, color: AppColors.gold, size: 46),
          const SizedBox(height: 6),
          const Text(
            'Game Over',
            style: TextStyle(color: AppColors.danger, fontSize: 28, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(AppAssets.luckyStar, width: 26, height: 26),
              const SizedBox(width: 8),
              Text(
                '$score',
                style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          if (isNewBest) ...[
            const SizedBox(height: 6),
            const Text('New Best!',
                style: TextStyle(color: AppColors.emerald, fontWeight: FontWeight.w700)),
          ] else ...[
            const SizedBox(height: 6),
            Text('Best: $bestScore',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
          ],
          const SizedBox(height: 22),
          FancyButton(label: 'Play Again', icon: Icons.replay_rounded, onPressed: onRestart, width: 220),
          const SizedBox(height: 12),
          FancyButton(label: 'Home', filled: false, onPressed: onHome, width: 220, fontSize: 18),
        ],
      ),
    );
  }
}
