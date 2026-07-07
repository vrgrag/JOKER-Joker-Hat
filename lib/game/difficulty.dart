import 'dart:math';

/// Pure functions that translate the player's progress (how many correct
/// guesses they have landed) into the difficulty knobs described by the game
/// design: more pedestals, faster teleports, shorter reaction windows.
class Difficulty {
  Difficulty._();

  /// Every [correctPerLevel] successful guesses bumps the level by one.
  static const int correctPerLevel = 4;

  static int levelForCorrect(int totalCorrect) =>
      1 + (totalCorrect ~/ correctPerLevel);

  static int pedestalCount(int level) =>
      (3 + (level - 1) ~/ 2).clamp(3, 6);

  /// Time (ms) the warning glow stays lit before the hat commits to a spot.
  /// This is the player's reaction window and shrinks as levels rise.
  static int reactionWindowMs(int level) =>
      (1450 - (level - 1) * 95).clamp(480, 1450);

  /// How long the hat lingers on the winning pedestal / how long feedback
  /// plays before the next teleport begins. Represents "teleport speed".
  static int revealPauseMs(int level) =>
      (620 - (level - 1) * 22).clamp(320, 620);

  /// Enemy spawn cadence (ms between new threats appearing).
  static int enemySpawnMs(int level) =>
      (2350 - (level - 1) * 110).clamp(900, 2350);

  /// How long an enemy takes to travel from spawn to the hero (ms). Lower is
  /// faster / more dangerous.
  static int enemyTravelMs(int level) =>
      (4600 - (level - 1) * 160).clamp(2100, 4600);

  /// Consecutive correct guesses required to unleash a Hat Magic board clear.
  static const int hatMagicCombo = 6;

  static int pickTarget(Random rng, int pedestalCount, int? avoid) {
    if (pedestalCount <= 1) return 0;
    int next;
    do {
      next = rng.nextInt(pedestalCount);
    } while (next == avoid);
    return next;
  }
}
