import '../models/arrow_direction.dart';
import '../models/arrow_entity.dart';
import '../models/arrow_level.dart';
import '../models/grid_point.dart';

/// Result of checking whether an arrow can exit along its arrowhead ray.
class CollisionResult {
  final bool isBlocked;
  final int? blockerArrowId;
  final GridPoint? hitPoint;
  final int? distanceCells;

  const CollisionResult.clear()
      : isBlocked = false,
        blockerArrowId = null,
        hitPoint = null,
        distanceCells = null;

  const CollisionResult.blocked({
    required this.blockerArrowId,
    required this.hitPoint,
    required this.distanceCells,
  }) : isBlocked = true;
}

/// Detailed verification report for a level's structural validity and solvability.
class SolvabilityReport {
  final bool isValidGeometry;
  final bool isSolvable;
  final int dependencyWaves;
  final List<int> clearingOrder;
  final String? failureReason;

  const SolvabilityReport({
    required this.isValidGeometry,
    required this.isSolvable,
    required this.dependencyWaves,
    required this.clearingOrder,
    this.failureReason,
  });
}

/// Efficient grid-based collision detection, solvability verification, and hint scoring.
class ArrowCollisionEngine {
  const ArrowCollisionEngine._();

  /// Builds an [rows] x [cols] matrix storing the occupying arrow's ID, or -1 if empty.
  static List<List<int>> buildOccupancyGrid(
    int rows,
    int cols,
    Iterable<ArrowEntity> activeArrows,
  ) {
    final grid = List<List<int>>.generate(
      rows,
      (_) => List<int>.filled(cols, -1),
    );
    for (final arrow in activeArrows) {
      for (final cell in arrow.cells) {
        if (cell.inBounds(rows, cols)) {
          grid[cell.row][cell.col] = arrow.id;
        }
      }
    }
    return grid;
  }

  /// Checks whether [arrow] can exit off the board in [arrow.direction] without
  /// colliding with any other arrow currently present in [occupancy].
  static CollisionResult checkArrowExit(
    ArrowEntity arrow,
    List<List<int>> occupancy,
    int rows,
    int cols,
  ) {
    final dir = arrow.direction;
    int r = arrow.head.row + dir.dr;
    int c = arrow.head.col + dir.dc;
    int step = 1;

    while (r >= 0 && r < rows && c >= 0 && c < cols) {
      final cellOccupant = occupancy[r][c];
      if (cellOccupant != -1 && cellOccupant != arrow.id) {
        return CollisionResult.blocked(
          blockerArrowId: cellOccupant,
          hitPoint: GridPoint(r, c),
          distanceCells: step,
        );
      }
      r += dir.dr;
      c += dir.dc;
      step++;
    }

    return const CollisionResult.clear();
  }

  /// Convenience check for whether [arrow] is clear to exit given [activeArrows].
  static bool canArrowExit(
    ArrowEntity arrow,
    int rows,
    int cols,
    Iterable<ArrowEntity> activeArrows,
  ) {
    final occupancy = buildOccupancyGrid(rows, cols, activeArrows);
    return !checkArrowExit(arrow, occupancy, rows, cols).isBlocked;
  }

  /// Returns all currently active arrows whose exit rays are unobstructed.
  static List<ArrowEntity> findUnblockedArrows(
    ArrowLevel level,
    Set<int> clearedArrowIds,
  ) {
    final active = level.arrows
        .where((a) => !clearedArrowIds.contains(a.id))
        .toList(growable: false);
    if (active.isEmpty) return const [];

    final occupancy = buildOccupancyGrid(level.rows, level.cols, active);
    final unblocked = <ArrowEntity>[];
    for (final arrow in active) {
      if (!checkArrowExit(arrow, occupancy, level.rows, level.cols).isBlocked) {
        unblocked.add(arrow);
      }
    }
    return unblocked;
  }

  /// Suggests the best unblocked arrow ID to clear next, prioritizing arrows that
  /// directly unblock the most blocked arrows.
  static int? suggestHintArrowId(
    ArrowLevel level,
    Set<int> clearedArrowIds,
  ) {
    final active = level.arrows
        .where((a) => !clearedArrowIds.contains(a.id))
        .toList(growable: false);
    if (active.isEmpty) return null;

    final occupancy = buildOccupancyGrid(level.rows, level.cols, active);
    final unblocked = <ArrowEntity>[];
    final blocked = <ArrowEntity>[];

    for (final arrow in active) {
      final res = checkArrowExit(arrow, occupancy, level.rows, level.cols);
      if (res.isBlocked) {
        blocked.add(arrow);
      } else {
        unblocked.add(arrow);
      }
    }

    if (unblocked.isEmpty) return null;
    if (unblocked.length == 1) return unblocked.first.id;

    // Score each candidate by how many currently blocked arrows become unblocked
    // immediately after removing it, then by how many rays pass through it.
    ArrowEntity best = unblocked.first;
    int bestImmediateUnblocks = -1;
    int bestDirectHits = -1;

    for (final candidate in unblocked) {
      // Temporarily clear candidate from occupancy.
      for (final cell in candidate.cells) {
        occupancy[cell.row][cell.col] = -1;
      }

      int immediateUnblocks = 0;
      for (final other in blocked) {
        if (!checkArrowExit(other, occupancy, level.rows, level.cols).isBlocked) {
          immediateUnblocks++;
        }
      }

      // Restore candidate.
      for (final cell in candidate.cells) {
        occupancy[cell.row][cell.col] = candidate.id;
      }

      int directHits = 0;
      for (final other in blocked) {
        if (_rayPassesThroughArrow(other, candidate, level.rows, level.cols)) {
          directHits++;
        }
      }

      if (immediateUnblocks > bestImmediateUnblocks ||
          (immediateUnblocks == bestImmediateUnblocks &&
              directHits > bestDirectHits)) {
        best = candidate;
        bestImmediateUnblocks = immediateUnblocks;
        bestDirectHits = directHits;
      }
    }

    return best.id;
  }

  static bool _rayPassesThroughArrow(
    ArrowEntity source,
    ArrowEntity target,
    int rows,
    int cols,
  ) {
    final dir = source.direction;
    int r = source.head.row + dir.dr;
    int c = source.head.col + dir.dc;
    while (r >= 0 && r < rows && c >= 0 && c < cols) {
      if (target.occupies(GridPoint(r, c))) return true;
      r += dir.dr;
      c += dir.dc;
    }
    return false;
  }

  /// Checks whether [point] lies strictly in front of [head] along [direction].
  static bool isPointOnExitRay(
    GridPoint point,
    GridPoint head,
    ArrowDirection direction,
  ) {
    final dr = point.row - head.row;
    final dc = point.col - head.col;
    if (direction.dr == 0) {
      if (dr != 0) return false;
      return direction.dc > 0 ? dc > 0 : dc < 0;
    } else {
      if (dc != 0) return false;
      return direction.dr > 0 ? dr > 0 : dr < 0;
    }
  }

  /// Validates geometry (contiguous cells, no overlaps, valid head direction,
  /// no self-blocking) and verifies 100% solvability via wave peeling.
  static SolvabilityReport analyzeSolvability(ArrowLevel level) {
    if (level.arrows.isEmpty) {
      return const SolvabilityReport(
        isValidGeometry: false,
        isSolvable: false,
        dependencyWaves: 0,
        clearingOrder: [],
        failureReason: 'Level has no arrows.',
      );
    }

    final seenIds = <int>{};
    final occupancy = List<List<int>>.generate(
      level.rows,
      (_) => List<int>.filled(level.cols, -1),
    );

    for (final arrow in level.arrows) {
      if (!seenIds.add(arrow.id)) {
        return SolvabilityReport(
          isValidGeometry: false,
          isSolvable: false,
          dependencyWaves: 0,
          clearingOrder: const [],
          failureReason: 'Duplicate arrow id ${arrow.id}.',
        );
      }
      if (arrow.cells.length < 2) {
        return SolvabilityReport(
          isValidGeometry: false,
          isSolvable: false,
          dependencyWaves: 0,
          clearingOrder: const [],
          failureReason: 'Arrow ${arrow.id} has fewer than 2 cells.',
        );
      }

      for (int i = 0; i < arrow.cells.length; i++) {
        final cell = arrow.cells[i];
        if (!cell.inBounds(level.rows, level.cols)) {
          return SolvabilityReport(
            isValidGeometry: false,
            isSolvable: false,
            dependencyWaves: 0,
            clearingOrder: const [],
            failureReason: 'Arrow ${arrow.id} has out-of-bounds cell $cell.',
          );
        }
        if (occupancy[cell.row][cell.col] != -1) {
          return SolvabilityReport(
            isValidGeometry: false,
            isSolvable: false,
            dependencyWaves: 0,
            clearingOrder: const [],
            failureReason: 'Cell overlap at $cell for arrow ${arrow.id}.',
          );
        }
        occupancy[cell.row][cell.col] = arrow.id;

        if (i > 0 && !arrow.cells[i - 1].isOrthogonallyAdjacentTo(cell)) {
          return SolvabilityReport(
            isValidGeometry: false,
            isSolvable: false,
            dependencyWaves: 0,
            clearingOrder: const [],
            failureReason: 'Non-adjacent cells in arrow ${arrow.id}.',
          );
        }

        if (i < arrow.cells.length - 1 &&
            isPointOnExitRay(cell, arrow.head, arrow.direction)) {
          return SolvabilityReport(
            isValidGeometry: false,
            isSolvable: false,
            dependencyWaves: 0,
            clearingOrder: const [],
            failureReason: 'Arrow ${arrow.id} points into its own body.',
          );
        }
      }

      final neck = arrow.neck;
      final head = arrow.head;
      final expectedDir = ArrowDirection.fromDelta(
        head.row - neck.row,
        head.col - neck.col,
      );
      if (expectedDir != arrow.direction) {
        return SolvabilityReport(
          isValidGeometry: false,
          isSolvable: false,
          dependencyWaves: 0,
          clearingOrder: const [],
          failureReason: 'Arrow ${arrow.id} direction mismatch.',
        );
      }
    }

    // Wave peeling simulation: remove all unblocked arrows each wave.
    final remaining = List<ArrowEntity>.from(level.arrows);
    final clearingOrder = <int>[];
    int waves = 0;

    while (remaining.isNotEmpty) {
      final waveCleared = <ArrowEntity>[];
      for (final arrow in remaining) {
        if (!checkArrowExit(arrow, occupancy, level.rows, level.cols).isBlocked) {
          waveCleared.add(arrow);
        }
      }

      if (waveCleared.isEmpty) {
        return SolvabilityReport(
          isValidGeometry: true,
          isSolvable: false,
          dependencyWaves: waves,
          clearingOrder: clearingOrder,
          failureReason:
              'Deadlock detected with ${remaining.length} arrows remaining.',
        );
      }

      waves++;
      for (final cleared in waveCleared) {
        clearingOrder.add(cleared.id);
        for (final cell in cleared.cells) {
          occupancy[cell.row][cell.col] = -1;
        }
      }
      remaining.removeWhere((a) => waveCleared.contains(a));
    }

    return SolvabilityReport(
      isValidGeometry: true,
      isSolvable: true,
      dependencyWaves: waves,
      clearingOrder: clearingOrder,
    );
  }
}
