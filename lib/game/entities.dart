enum EnemyType { imp, crow }

/// A single threat drifting from the edge of the stage towards the hero.
/// Positions are resolved lazily by the widget layer from [progress] so the
/// controller stays free of any `BuildContext`/size knowledge.
class EnemyEntity {
  EnemyEntity({
    required this.id,
    required this.type,
    required this.spawnFractionX,
    required this.spawnMs,
    required this.travelMs,
  });

  final int id;
  final EnemyType type;

  /// Horizontal spawn point, 0..1 fraction of the stage width.
  final double spawnFractionX;
  final double spawnMs;
  final double travelMs;

  /// Set once the enemy is destroyed (by a magic wave) or has struck home.
  double? deathMs;
  bool reachedHero = false;

  double progressAt(double nowMs) {
    final p = (nowMs - spawnMs) / travelMs;
    return p.clamp(0.0, 1.0);
  }

  bool get isDying => deathMs != null;
}

/// A ring of magic that expands outward from a pedestal (or the whole stage
/// for Hat Magic) and wipes out nearby enemies.
class WaveEffect {
  WaveEffect({
    required this.id,
    required this.startMs,
    required this.originPedestal,
    required this.isMagic,
  });

  final int id;
  final double startMs;

  /// Null when the wave originates from every pedestal at once (Hat Magic).
  final int? originPedestal;
  final bool isMagic;

  static const double durationMs = 700;

  double progressAt(double nowMs) =>
      ((nowMs - startMs) / durationMs).clamp(0.0, 1.0);

  bool get isFinished => false;
}

enum RoundPhase { warning, reveal }

class MissMarker {
  MissMarker({required this.pedestalIndex, required this.startMs});
  final int pedestalIndex;
  final double startMs;
  static const double durationMs = 420;
}
