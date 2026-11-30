import 'package:flutter/foundation.dart';
import 'arrow_direction.dart';
import 'grid_point.dart';

/// Represents a single straight or multi-bend arrow on the Arrow Escape grid.
///
/// [cells] are ordered from tail (`cells.first`) to head (`cells.last`).
/// Adjacent cells must differ by 1 orthogonal step, and [direction] matches
/// the vector from the neck (`cells[length - 2]`) to the head (`cells.last`).
@immutable
class ArrowEntity {
  final int id;
  final List<GridPoint> cells;
  final ArrowDirection direction;

  ArrowEntity({
    required this.id,
    required List<GridPoint> cells,
    required this.direction,
  }) : assert(cells.length >= 2, 'An arrow must occupy at least 2 cells.'),
       cells = List<GridPoint>.unmodifiable(cells);

  GridPoint get tail => cells.first;
  GridPoint get neck => cells[cells.length - 2];
  GridPoint get head => cells.last;
  int get length => cells.length;

  /// Number of 90-degree turns along the arrow's spine.
  int get bendCount {
    if (cells.length < 3) return 0;
    int bends = 0;
    int prevDr = cells[1].row - cells[0].row;
    int prevDc = cells[1].col - cells[0].col;
    for (int i = 2; i < cells.length; i++) {
      final dr = cells[i].row - cells[i - 1].row;
      final dc = cells[i].col - cells[i - 1].col;
      if (dr != prevDr || dc != prevDc) {
        bends++;
      }
      prevDr = dr;
      prevDc = dc;
    }
    return bends;
  }

  bool occupies(GridPoint point) => cells.contains(point);
}
