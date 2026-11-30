import 'package:flutter/foundation.dart';
import 'arrow_direction.dart';

/// Immutable integer grid coordinate (row, col).
@immutable
class GridPoint {
  final int row;
  final int col;

  const GridPoint(this.row, this.col);

  GridPoint step(ArrowDirection direction, [int count = 1]) {
    return GridPoint(
      row + direction.dr * count,
      col + direction.dc * count,
    );
  }

  bool isOrthogonallyAdjacentTo(GridPoint other) {
    final dr = (row - other.row).abs();
    final dc = (col - other.col).abs();
    return dr + dc == 1;
  }

  bool inBounds(int rows, int cols) {
    return row >= 0 && row < rows && col >= 0 && col < cols;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GridPoint && other.row == row && other.col == col);
  }

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'GridPoint($row, $col)';
}
