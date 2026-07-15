import 'package:flutter/material.dart';

import '../bridge/insight.dart';
import '../core/app_colors.dart';
import '../core/assets.dart';
import '../game/entities.dart';
import '../game/game_controller.dart';
import '../game/pedestal_layout.dart';
import '../services/prefs_service.dart';
import '../widgets/enemy_widget.dart';
import '../widgets/game_hud.dart';
import '../widgets/overlay_panels.dart';
import '../widgets/pedestal_widget.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final GameController _controller;
  int _bestScore = 0;
  bool _scoreSubmitted = false;
  bool _isNewBest = false;

  @override
  void initState() {
    super.initState();
    _controller = GameController()..addListener(_onControllerTick);
    Insight.screen('game');
    _controller.start();
    PrefsService.instance().then((p) {
      if (mounted) setState(() => _bestScore = p.bestScore);
    });
  }

  void _onControllerTick() {
    if (_controller.isGameOver && !_scoreSubmitted) {
      _scoreSubmitted = true;
      _submitScore();
    }
  }

  Future<void> _submitScore() async {
    final prefs = await PrefsService.instance();
    final isNew = await prefs.submitScore(_controller.score);
    if (mounted) {
      setState(() {
        _isNewBest = isNew;
        _bestScore = prefs.bestScore;
      });
    }
  }

  void _restart() {
    _scoreSubmitted = false;
    _isNewBest = false;
    _controller.start();
  }

  void _goHome() {
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_controller.isGameOver) {
          _goHome();
        } else {
          _controller.pause();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.deepPurple,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(AppAssets.background, fit: BoxFit.cover),
            DecoratedBox(decoration: BoxDecoration(gradient: AppColors.stageVignette)),
            SafeArea(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => _buildGameLayer(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameLayer(BuildContext context) {
    final c = _controller;
    final now = c.nowMs;

    return Column(
      children: [
        GameHud(
          score: c.score,
          lives: c.lives,
          maxLives: c.startingLives,
          level: c.level,
          combo: c.combo,
          onPause: c.pause,
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stageSize = Size(constraints.maxWidth, constraints.maxHeight);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  ..._buildEnemies(c, now, stageSize),
                  _buildHero(stageSize),
                  ..._buildPedestals(c, now, stageSize),
                  _buildHitFlash(c, now),
                  if (c.lastRoundWasHatMagic &&
                      now - (c.waves.isNotEmpty ? c.waves.last.startMs : -10000) <
                          WaveEffect.durationMs)
                    _buildHatMagicBanner(stageSize),
                  if (c.isPaused && !c.isGameOver)
                    PauseOverlay(
                      onResume: c.resume,
                      onRestart: () {
                        _restart();
                      },
                      onHome: _goHome,
                    ),
                  if (c.isGameOver)
                    GameOverOverlay(
                      score: c.score,
                      bestScore: _bestScore,
                      isNewBest: _isNewBest,
                      onRestart: _restart,
                      onHome: _goHome,
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHero(Size stageSize) {
    final size = stageSize.width * 0.4;
    return Align(
      alignment: heroAlignment,
      child: IgnorePointer(
        child: Image.asset(AppAssets.hero, width: size, filterQuality: FilterQuality.high),
      ),
    );
  }

  List<Widget> _buildPedestals(GameController c, double now, Size stageSize) {
    final alignments = pedestalAlignments(c.pedestalCount);
    final pedestalSize = c.pedestalCount <= 4
        ? stageSize.width * 0.225
        : stageSize.width * 0.195;

    return List.generate(c.pedestalCount, (i) {
      final isGlowing = c.phase == RoundPhase.warning && c.targetPedestal == i;
      final showHat = c.hatVisiblePedestals.contains(i);

      double? waveProgress;
      bool isMagic = false;
      for (final w in c.waves) {
        final matches = w.originPedestal == i || (w.isMagic && showHat);
        if (matches) {
          waveProgress = w.progressAt(now);
          isMagic = w.isMagic;
        }
      }

      double? missProgress;
      for (final m in c.missMarkers) {
        if (m.pedestalIndex == i) {
          missProgress = ((now - m.startMs) / MissMarker.durationMs).clamp(0.0, 1.0);
        }
      }

      double hatPop = 1.0;
      if (showHat && c.phase == RoundPhase.reveal) {
        final t = ((now - c.revealStartMs) / 220).clamp(0.0, 1.0);
        hatPop = Curves.elasticOut.transform(t).clamp(0.0, 1.3);
        if (t == 0) hatPop = 0.2;
      }

      return Align(
        alignment: alignments[i],
        child: PedestalWidget(
          size: pedestalSize,
          isGlowing: isGlowing,
          glowPulse: sinePulse(now),
          showHat: showHat,
          hatPop: hatPop,
          waveProgress: waveProgress,
          isMagicWave: isMagic,
          missProgress: missProgress,
          onTap: () => c.onPedestalTap(i),
        ),
      );
    });
  }

  List<Widget> _buildEnemies(GameController c, double now, Size stageSize) {
    final baseSize = stageSize.width * 0.17;
    return c.enemies.map((e) {
      final progress = e.progressAt(now);
      final spawnAlign = Alignment(-1 + 2 * e.spawnFractionX, -1.05);
      final align = Alignment.lerp(spawnAlign, heroAlignment, progress)!;
      final deathProgress = e.isDying
          ? ((now - e.deathMs!) / 360).clamp(0.0, 1.0)
          : null;
      return Align(
        key: ValueKey(e.id),
        alignment: align,
        child: EnemyWidget(
          enemy: e,
          progress: progress,
          deathProgress: deathProgress,
          baseSize: baseSize,
        ),
      );
    }).toList();
  }

  Widget _buildHitFlash(GameController c, double now) {
    const flashDurationMs = 380;
    final elapsed = now - c.lastHitFlashMs;
    if (elapsed < 0 || elapsed > flashDurationMs) return const SizedBox.shrink();
    final opacity = (1 - elapsed / flashDurationMs) * 0.45;
    return IgnorePointer(
      child: Container(color: AppColors.danger.withValues(alpha: opacity)),
    );
  }

  Widget _buildHatMagicBanner(Size stageSize) {
    return Align(
      alignment: const Alignment(0, -0.9),
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            gradient: AppColors.goldButton,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 14)],
          ),
          child: const Text(
            'HAT MAGIC!',
            style: TextStyle(
              color: AppColors.deepPurple,
              fontWeight: FontWeight.w900,
              fontSize: 20,
              letterSpacing: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}
