import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'difficulty.dart';
import 'entities.dart';

/// Drives the whole "predict the hat" loop: teleport rounds, the enemy tide,
/// scoring, lives and the escalating difficulty curve. Rendering widgets
/// simply listen to this [ChangeNotifier] and read its snapshot each frame.
class GameController extends ChangeNotifier {
  GameController({this.startingLives = 3, Random? random})
      : _rng = random ?? Random();

  final Random _rng;
  final int startingLives;

  static const int _tickMs = 16;
  Timer? _ticker;
  final Stopwatch _clock = Stopwatch();
  double _pausedAtMs = 0;

  // ---- Core progression -----------------------------------------------
  int score = 0;
  int lives = 0;
  int combo = 0;
  int bestCombo = 0;
  int totalCorrect = 0;
  int level = 1;
  bool isGameOver = false;
  bool isPaused = false;

  // ---- Round state -------------------------------------------------------
  RoundPhase phase = RoundPhase.warning;
  int pedestalCount = 3;
  int targetPedestal = 0;
  int? guessPedestal;
  bool _guessLockedThisRound = false;
  double warningStartMs = 0;
  double warningDurationMs = 1450;
  double revealStartMs = 0;
  double revealDurationMs = 620;
  bool lastRoundCorrect = false;
  bool lastRoundWasHatMagic = false;
  List<int> hatVisiblePedestals = const [];

  // ---- Effects -------------------------------------------------------
  final List<WaveEffect> waves = [];
  final List<MissMarker> missMarkers = [];
  int _effectIdSeq = 0;
  double lastHitFlashMs = -10000;
  double lastStarPopMs = -10000;

  // ---- Enemies -------------------------------------------------------
  final List<EnemyEntity> enemies = [];
  int _enemyIdSeq = 0;
  double _nextEnemySpawnMs = 0;

  double get nowMs =>
      isPaused ? _pausedAtMs : _clock.elapsedMilliseconds.toDouble();

  /// Resets every stat and (re)starts the game loop. Safe to call again on
  /// the same instance to restart a run without recreating the controller.
  void start() {
    _ticker?.cancel();
    score = 0;
    lives = startingLives;
    combo = 0;
    bestCombo = 0;
    totalCorrect = 0;
    level = 1;
    isGameOver = false;
    isPaused = false;
    enemies.clear();
    waves.clear();
    missMarkers.clear();
    pedestalCount = Difficulty.pedestalCount(level);
    warningDurationMs = Difficulty.reactionWindowMs(level).toDouble();
    revealDurationMs = Difficulty.revealPauseMs(level).toDouble();

    _clock
      ..reset()
      ..start();
    _nextEnemySpawnMs = Difficulty.enemySpawnMs(level).toDouble();
    _beginWarning(0);

    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: _tickMs), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void pause() {
    if (isPaused || isGameOver) return;
    _pausedAtMs = _clock.elapsedMilliseconds.toDouble();
    _clock.stop();
    isPaused = true;
    notifyListeners();
  }

  void resume() {
    if (!isPaused || isGameOver) return;
    _clock.start();
    isPaused = false;
    notifyListeners();
  }

  // ---- Round machinery -------------------------------------------------

  void _beginWarning(double now) {
    phase = RoundPhase.warning;
    guessPedestal = null;
    _guessLockedThisRound = false;
    hatVisiblePedestals = const [];
    targetPedestal = Difficulty.pickTarget(_rng, pedestalCount, targetPedestal);
    warningStartMs = now;
    warningDurationMs = Difficulty.reactionWindowMs(level).toDouble();
  }

  void onPedestalTap(int index) {
    if (isGameOver || isPaused) return;
    if (phase != RoundPhase.warning || _guessLockedThisRound) return;
    _guessLockedThisRound = true;
    guessPedestal = index;
    _resolveRound(nowMs);
  }

  void _resolveRound(double now) {
    final correct = guessPedestal == targetPedestal;
    lastRoundCorrect = correct;
    lastRoundWasHatMagic = false;

    if (correct) {
      totalCorrect++;
      combo++;
      bestCombo = max(bestCombo, combo);
      final leveledUp = Difficulty.levelForCorrect(totalCorrect) != level;
      level = Difficulty.levelForCorrect(totalCorrect);
      if (leveledUp) {
        pedestalCount = Difficulty.pedestalCount(level);
      }

      final triggerMagic = combo > 0 && combo % Difficulty.hatMagicCombo == 0;
      if (triggerMagic) {
        lastRoundWasHatMagic = true;
        hatVisiblePedestals = List.generate(pedestalCount, (i) => i);
        score += pedestalCount;
        waves.add(WaveEffect(
          id: _effectIdSeq++,
          startMs: now,
          originPedestal: null,
          isMagic: true,
        ));
        _clearAllEnemies(now);
        HapticFeedback.heavyImpact();
      } else {
        hatVisiblePedestals = [targetPedestal];
        score += 1;
        waves.add(WaveEffect(
          id: _effectIdSeq++,
          startMs: now,
          originPedestal: targetPedestal,
          isMagic: false,
        ));
        _clearAllEnemies(now);
        HapticFeedback.mediumImpact();
      }
      lastStarPopMs = now;
    } else {
      combo = 0;
      hatVisiblePedestals = [targetPedestal];
      if (guessPedestal != null) {
        missMarkers.add(MissMarker(pedestalIndex: guessPedestal!, startMs: now));
        HapticFeedback.selectionClick();
      }
    }

    phase = RoundPhase.reveal;
    revealStartMs = now;
    revealDurationMs = Difficulty.revealPauseMs(level).toDouble();
  }

  void _clearAllEnemies(double now) {
    for (final e in enemies) {
      if (!e.isDying) {
        e.deathMs = now;
      }
    }
  }

  // ---- Main loop -------------------------------------------------------

  void _tick() {
    if (isPaused || isGameOver) return;
    final now = nowMs;

    _updateEnemies(now);
    _spawnEnemiesIfDue(now);
    _advanceRoundState(now);
    _pruneEffects(now);

    if (lives <= 0 && !isGameOver) {
      isGameOver = true;
      _ticker?.cancel();
    }

    notifyListeners();
  }

  void _advanceRoundState(double now) {
    if (phase == RoundPhase.warning) {
      if (!_guessLockedThisRound && now - warningStartMs >= warningDurationMs) {
        guessPedestal = null;
        _guessLockedThisRound = true;
        _resolveRound(now);
      }
    } else {
      if (now - revealStartMs >= revealDurationMs) {
        _beginWarning(now);
      }
    }
  }

  void _updateEnemies(double now) {
    const deathAnimMs = 360;
    for (final e in enemies) {
      if (e.isDying) continue;
      if (e.progressAt(now) >= 1.0 && !e.reachedHero) {
        e.reachedHero = true;
        e.deathMs = now;
        lives = max(0, lives - 1);
        lastHitFlashMs = now;
        HapticFeedback.heavyImpact();
      }
    }
    enemies.removeWhere((e) => e.isDying && now - e.deathMs! > deathAnimMs);
  }

  void _spawnEnemiesIfDue(double now) {
    if (now < _nextEnemySpawnMs) return;
    final interval = Difficulty.enemySpawnMs(level);
    _nextEnemySpawnMs = now + interval + _rng.nextInt(240) - 120;
    enemies.add(EnemyEntity(
      id: _enemyIdSeq++,
      type: _rng.nextBool() ? EnemyType.imp : EnemyType.crow,
      spawnFractionX: 0.08 + _rng.nextDouble() * 0.84,
      spawnMs: now,
      travelMs: Difficulty.enemyTravelMs(level).toDouble(),
    ));
  }

  void _pruneEffects(double now) {
    waves.removeWhere((w) => now - w.startMs > WaveEffect.durationMs);
    missMarkers.removeWhere((m) => now - m.startMs > MissMarker.durationMs);
  }

  double reactionRemainingFraction(double now) {
    if (phase != RoundPhase.warning) return 0;
    final elapsed = now - warningStartMs;
    return (1 - elapsed / warningDurationMs).clamp(0.0, 1.0);
  }
}
