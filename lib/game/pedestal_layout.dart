import 'package:flutter/widgets.dart';

/// Returns the on-stage [Alignment] for every pedestal for a given count
/// (3..6), arranged so the layout stays readable and centered as more
/// pedestals are added at higher difficulty levels.
List<Alignment> pedestalAlignments(int count) {
  switch (count) {
    case 3:
      return const [Alignment(-0.72, -0.30), Alignment(0.0, -0.30), Alignment(0.72, -0.30)];
    case 4:
      return const [
        Alignment(-0.80, -0.30),
        Alignment(-0.27, -0.30),
        Alignment(0.27, -0.30),
        Alignment(0.80, -0.30),
      ];
    case 5:
      return const [
        Alignment(-0.72, -0.60),
        Alignment(0.0, -0.60),
        Alignment(0.72, -0.60),
        Alignment(-0.36, -0.06),
        Alignment(0.36, -0.06),
      ];
    case 6:
    default:
      return const [
        Alignment(-0.72, -0.60),
        Alignment(0.0, -0.60),
        Alignment(0.72, -0.60),
        Alignment(-0.72, -0.06),
        Alignment(0.0, -0.06),
        Alignment(0.72, -0.06),
      ];
  }
}

const Alignment heroAlignment = Alignment(0.0, 0.74);
