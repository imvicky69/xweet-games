import 'package:flutter/foundation.dart';
import 'arrow_entity.dart';

/// Immutable definition of an Arrow Escape puzzle level.
@immutable
class ArrowLevel {
  final int levelNumber;
  final int rows;
  final int cols;
  final int seed;
  final List<ArrowEntity> arrows;
  final int dependencyWaves;

  ArrowLevel({
    required this.levelNumber,
    required this.rows,
    required this.cols,
    required this.seed,
    required List<ArrowEntity> arrows,
    required this.dependencyWaves,
  }) : arrows = List<ArrowEntity>.unmodifiable(arrows);

  int get totalCells => rows * cols;

  int get occupiedCells {
    int sum = 0;
    for (final arrow in arrows) {
      sum += arrow.length;
    }
    return sum;
  }

  double get fillRatio => totalCells == 0 ? 0 : occupiedCells / totalCells;

  ArrowEntity? arrowById(int id) {
    for (final arrow in arrows) {
      if (arrow.id == id) return arrow;
    }
    return null;
  }
}
