import 'dart:math';

import '../models/arrow_direction.dart';
import '../models/arrow_entity.dart';
import '../models/arrow_level.dart';
import '../models/grid_point.dart';
import 'arrow_collision_engine.dart';

class _LevelSpec {
  final int rows;
  final int cols;
  final int minLen;
  final int maxLen;
  final int maxBends;
  final double bendBias;
  final double targetFill;
  final int minWaves;

  const _LevelSpec({
    required this.rows,
    required this.cols,
    required this.minLen,
    required this.maxLen,
    required this.maxBends,
    required this.bendBias,
    required this.targetFill,
    required this.minWaves,
  });
}

class _HeadCandidate {
  final GridPoint head;
  final ArrowDirection direction;
  final int score;

  const _HeadCandidate({
    required this.head,
    required this.direction,
    required this.score,
  });
}

/// Deterministic, offline procedural level generator with guaranteed solvability.
///
/// Uses reverse-order placement (peeling in reverse) combined with a guided
/// tight-packing walk, tail-extension mopping, and an independent forward
/// topological solver check.
class ArrowLevelGenerator {
  const ArrowLevelGenerator._();

  static _LevelSpec _specForLevel(int levelNumber) {
    final lvl = levelNumber < 1 ? 1 : levelNumber;
    if (lvl == 1) {
      return const _LevelSpec(
        rows: 4,
        cols: 4,
        minLen: 2,
        maxLen: 3,
        maxBends: 1,
        bendBias: 0.25,
        targetFill: 0.72,
        minWaves: 2,
      );
    }
    if (lvl == 2) {
      return const _LevelSpec(
        rows: 4,
        cols: 4,
        minLen: 2,
        maxLen: 4,
        maxBends: 1,
        bendBias: 0.35,
        targetFill: 0.78,
        minWaves: 2,
      );
    }
    if (lvl <= 4) {
      return const _LevelSpec(
        rows: 5,
        cols: 5,
        minLen: 2,
        maxLen: 5,
        maxBends: 2,
        bendBias: 0.42,
        targetFill: 0.80,
        minWaves: 3,
      );
    }
    if (lvl <= 7) {
      return const _LevelSpec(
        rows: 6,
        cols: 6,
        minLen: 2,
        maxLen: 5,
        maxBends: 3,
        bendBias: 0.46,
        targetFill: 0.83,
        minWaves: 3,
      );
    }
    if (lvl <= 11) {
      return const _LevelSpec(
        rows: 7,
        cols: 7,
        minLen: 2,
        maxLen: 6,
        maxBends: 3,
        bendBias: 0.50,
        targetFill: 0.85,
        minWaves: 4,
      );
    }
    if (lvl <= 16) {
      return const _LevelSpec(
        rows: 8,
        cols: 8,
        minLen: 2,
        maxLen: 6,
        maxBends: 4,
        bendBias: 0.52,
        targetFill: 0.86,
        minWaves: 4,
      );
    }
    if (lvl <= 22) {
      return const _LevelSpec(
        rows: 10,
        cols: 9,
        minLen: 2,
        maxLen: 7,
        maxBends: 4,
        bendBias: 0.54,
        targetFill: 0.86,
        minWaves: 4,
      );
    }
    if (lvl <= 30) {
      return const _LevelSpec(
        rows: 12,
        cols: 10,
        minLen: 2,
        maxLen: 7,
        maxBends: 5,
        bendBias: 0.56,
        targetFill: 0.87,
        minWaves: 5,
      );
    }
    if (lvl <= 40) {
      return const _LevelSpec(
        rows: 13,
        cols: 11,
        minLen: 2,
        maxLen: 8,
        maxBends: 5,
        bendBias: 0.58,
        targetFill: 0.87,
        minWaves: 5,
      );
    }
    return const _LevelSpec(
      rows: 14,
      cols: 12,
      minLen: 2,
      maxLen: 8,
      maxBends: 6,
      bendBias: 0.60,
      targetFill: 0.88,
      minWaves: 5,
    );
  }

  /// Generates a deterministic, guaranteed-solvable [ArrowLevel] for [levelNumber].
  static ArrowLevel generateLevel(int levelNumber, {int? seedOverride}) {
    final normalizedLevel = levelNumber < 1 ? 1 : levelNumber;
    final spec = _specForLevel(normalizedLevel);
    final baseSeed = seedOverride ?? _hashLevelSeed(normalizedLevel);

    ArrowLevel? bestLevel;
    double bestQuality = -1;

    final maxAttempts = spec.rows >= 10 ? 8 : 16;
    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      final attemptSeed = baseSeed ^ (attempt * 0x9E3779B9);
      final candidate = _generateAttempt(
        levelNumber: normalizedLevel,
        spec: spec,
        seed: attemptSeed,
      );
      if (candidate == null) continue;

      final report = ArrowCollisionEngine.analyzeSolvability(candidate);
      if (!report.isValidGeometry || !report.isSolvable) continue;

      int totalBends = 0;
      for (final arrow in candidate.arrows) {
        totalBends += arrow.bendCount;
      }

      final quality =
          candidate.fillRatio * 100 +
          report.dependencyWaves * 12 +
          totalBends * 1.5;

      final meetsTargets =
          candidate.fillRatio >= spec.targetFill &&
          report.dependencyWaves >= spec.minWaves &&
          (spec.maxBends == 0 || totalBends > 0 || normalizedLevel == 1);

      if (quality > bestQuality) {
        bestQuality = quality;
        bestLevel = ArrowLevel(
          levelNumber: normalizedLevel,
          rows: candidate.rows,
          cols: candidate.cols,
          seed: baseSeed,
          arrows: candidate.arrows,
          dependencyWaves: report.dependencyWaves,
        );
      }

      if (meetsTargets && attempt >= 2) {
        break;
      }
    }

    if (bestLevel != null) {
      return bestLevel;
    }

    return _buildDeterministicFallback(normalizedLevel, spec, baseSeed);
  }

  static int _hashLevelSeed(int levelNumber) {
    int x = (levelNumber * 2654435761) ^ 0x5A17C3;
    x = ((x >> 16) ^ x) * 0x45d9f3b;
    x = ((x >> 16) ^ x) * 0x45d9f3b;
    x = (x >> 16) ^ x;
    return x & 0x7FFFFFFF;
  }

  static ArrowLevel? _generateAttempt({
    required int levelNumber,
    required _LevelSpec spec,
    required int seed,
  }) {
    final rng = Random(seed);
    final rows = spec.rows;
    final cols = spec.cols;

    final grid = List<List<int>>.generate(
      rows,
      (_) => List<int>.filled(cols, -1),
    );
    // Tracks how many already-placed arrows have a ray passing through (r, c).
    final rayHeat = List<List<int>>.generate(
      rows,
      (_) => List<int>.filled(cols, 0),
    );

    final reversePlaced = <ArrowEntity>[];
    int nextId = 1;

    while (true) {
      final candidates = <_HeadCandidate>[];

      for (int r = 0; r < rows; r++) {
        for (int c = 0; c < cols; c++) {
          if (grid[r][c] != -1) continue;
          final head = GridPoint(r, c);

          for (final dir in ArrowDirection.values) {
            final neck = head.step(dir.opposite);
            if (!neck.inBounds(rows, cols) || grid[neck.row][neck.col] != -1) {
              continue;
            }
            if (!_isRayClear(head, dir, grid, rows, cols)) {
              continue;
            }

            // Prefer heads/necks that sit on existing exit rays (creates dependencies)
            // and cells in tighter pockets so we pack efficiently.
            final dependencyBonus =
                (rayHeat[head.row][head.col] + rayHeat[neck.row][neck.col]) * 25;
            final tightBonus =
                (4 - _countEmptyNeighbors(head, grid, rows, cols)) * 8 +
                (4 - _countEmptyNeighbors(neck, grid, rows, cols)) * 6;
            final jitter = rng.nextInt(14);

            candidates.add(
              _HeadCandidate(
                head: head,
                direction: dir,
                score: dependencyBonus + tightBonus + jitter,
              ),
            );
          }
        }
      }

      if (candidates.isEmpty) break;

      candidates.sort((a, b) => b.score.compareTo(a.score));
      final pickLimit = min(4, candidates.length);
      final chosen = candidates[rng.nextInt(pickLimit)];

      final targetLength =
          spec.minLen + rng.nextInt(spec.maxLen - spec.minLen + 1);
      final pathHeadToTail = _growBackwardPath(
        head: chosen.head,
        direction: chosen.direction,
        targetLength: targetLength,
        maxBends: spec.maxBends,
        bendBias: spec.bendBias,
        grid: grid,
        rayHeat: rayHeat,
        rows: rows,
        cols: cols,
        rng: rng,
      );

      final cellsTailToHead = pathHeadToTail.reversed.toList(growable: false);
      final arrow = ArrowEntity(
        id: nextId++,
        cells: cellsTailToHead,
        direction: chosen.direction,
      );

      for (final cell in arrow.cells) {
        grid[cell.row][cell.col] = arrow.id;
      }
      _incrementRayHeat(arrow.head, arrow.direction, rayHeat, rows, cols);
      reversePlaced.add(arrow);
    }

    if (reversePlaced.isEmpty) return null;

    // Reverse so natural forward order [A_1, ..., A_n] has ids 1..n cleanly.
    final arrows = <ArrowEntity>[];
    final ordered = reversePlaced.reversed.toList();

    // Mop up stray empty cells by extending tails when safe and solvable.
    _extendTailsIntoEmptyCells(
      ordered: ordered,
      grid: grid,
      rows: rows,
      cols: cols,
      spec: spec,
    );

    for (int i = 0; i < ordered.length; i++) {
      final a = ordered[i];
      arrows.add(
        ArrowEntity(
          id: i + 1,
          cells: a.cells,
          direction: a.direction,
        ),
      );
    }

    final provisional = ArrowLevel(
      levelNumber: levelNumber,
      rows: rows,
      cols: cols,
      seed: seed,
      arrows: arrows,
      dependencyWaves: 1,
    );

    final report = ArrowCollisionEngine.analyzeSolvability(provisional);
    if (!report.isValidGeometry || !report.isSolvable) {
      return null;
    }

    return ArrowLevel(
      levelNumber: levelNumber,
      rows: rows,
      cols: cols,
      seed: seed,
      arrows: arrows,
      dependencyWaves: report.dependencyWaves,
    );
  }

  static List<GridPoint> _growBackwardPath({
    required GridPoint head,
    required ArrowDirection direction,
    required int targetLength,
    required int maxBends,
    required double bendBias,
    required List<List<int>> grid,
    required List<List<int>> rayHeat,
    required int rows,
    required int cols,
    required Random rng,
  }) {
    final neck = head.step(direction.opposite);
    final path = <GridPoint>[head, neck];
    final visited = <GridPoint>{head, neck};

    int bendsSoFar = 0;
    ArrowDirection currentWalkDir = direction.opposite;

    while (path.length < targetLength) {
      final curr = path.last;
      final stepOptions = <_WalkOption>[];

      for (final dir in ArrowDirection.values) {
        final next = curr.step(dir);
        if (!next.inBounds(rows, cols)) continue;
        if (grid[next.row][next.col] != -1) continue;
        if (visited.contains(next)) continue;
        if (ArrowCollisionEngine.isPointOnExitRay(next, head, direction)) {
          continue;
        }

        final isBend = dir != currentWalkDir;
        if (isBend && bendsSoFar >= maxBends) {
          continue;
        }

        int score = 0;
        if (isBend) {
          score += rng.nextDouble() < bendBias ? 22 : -10;
        } else {
          score += rng.nextDouble() < bendBias ? 6 : 18;
        }

        // Packing heuristic: prefer cells with fewer open neighbors to fill corners.
        final openNeighbors = _countEmptyNeighbors(
          next,
          grid,
          rows,
          cols,
          extraBlocked: visited,
        );
        score += (4 - openNeighbors) * 12;

        // Dependency heuristic: prefer cells sitting on existing exit rays.
        score += rayHeat[next.row][next.col] * 14;
        score += rng.nextInt(8);

        stepOptions.add(_WalkOption(point: next, dir: dir, isBend: isBend, score: score));
      }

      if (stepOptions.isEmpty) break;

      stepOptions.sort((a, b) => b.score.compareTo(a.score));
      final chosen = stepOptions.first;
      path.add(chosen.point);
      visited.add(chosen.point);
      if (chosen.isBend) {
        bendsSoFar++;
      }
      currentWalkDir = chosen.dir;
    }

    return path;
  }

  static void _extendTailsIntoEmptyCells({
    required List<ArrowEntity> ordered,
    required List<List<int>> grid,
    required int rows,
    required int cols,
    required _LevelSpec spec,
  }) {
    bool improved = true;
    int guard = 0;
    final maxGuard = rows >= 10 ? 8 : 20;
    while (improved && guard < maxGuard) {
      improved = false;
      guard++;

      for (int i = 0; i < ordered.length; i++) {
        final arrow = ordered[i];
        if (arrow.length >= spec.maxLen + 2) continue;

        final tail = arrow.tail;
        for (final dir in ArrowDirection.values) {
          final candidate = tail.step(dir);
          if (!candidate.inBounds(rows, cols)) continue;
          if (grid[candidate.row][candidate.col] != -1) continue;
          if (ArrowCollisionEngine.isPointOnExitRay(
            candidate,
            arrow.head,
            arrow.direction,
          )) {
            continue;
          }

          final extendedCells = <GridPoint>[candidate, ...arrow.cells];
          final extendedArrow = ArrowEntity(
            id: arrow.id,
            cells: extendedCells,
            direction: arrow.direction,
          );
          if (extendedArrow.bendCount > spec.maxBends + 1) continue;

          // Verify solvability directly with the extended arrow.
          final testList = List<ArrowEntity>.from(ordered);
          testList[i] = extendedArrow;
          final testLevel = ArrowLevel(
            levelNumber: 1,
            rows: rows,
            cols: cols,
            seed: 0,
            arrows: testList,
            dependencyWaves: 1,
          );
          final report = ArrowCollisionEngine.analyzeSolvability(testLevel);
          if (report.isValidGeometry && report.isSolvable) {
            ordered[i] = extendedArrow;
            grid[candidate.row][candidate.col] = arrow.id;
            improved = true;
            break;
          }
        }
      }
    }
  }

  static bool _isRayClear(
    GridPoint head,
    ArrowDirection dir,
    List<List<int>> grid,
    int rows,
    int cols,
  ) {
    int r = head.row + dir.dr;
    int c = head.col + dir.dc;
    while (r >= 0 && r < rows && c >= 0 && c < cols) {
      if (grid[r][c] != -1) return false;
      r += dir.dr;
      c += dir.dc;
    }
    return true;
  }

  static void _incrementRayHeat(
    GridPoint head,
    ArrowDirection dir,
    List<List<int>> rayHeat,
    int rows,
    int cols,
  ) {
    int r = head.row + dir.dr;
    int c = head.col + dir.dc;
    while (r >= 0 && r < rows && c >= 0 && c < cols) {
      rayHeat[r][c]++;
      r += dir.dr;
      c += dir.dc;
    }
  }

  static int _countEmptyNeighbors(
    GridPoint point,
    List<List<int>> grid,
    int rows,
    int cols, {
    Set<GridPoint>? extraBlocked,
  }) {
    int count = 0;
    for (final dir in ArrowDirection.values) {
      final n = point.step(dir);
      if (!n.inBounds(rows, cols)) continue;
      if (grid[n.row][n.col] != -1) continue;
      if (extraBlocked != null && extraBlocked.contains(n)) continue;
      count++;
    }
    return count;
  }

  static ArrowLevel _buildDeterministicFallback(
    int levelNumber,
    _LevelSpec spec,
    int seed,
  ) {
    final arrows = <ArrowEntity>[];
    int id = 1;
    for (int r = 0; r < spec.rows; r++) {
      final dir = r.isEven ? ArrowDirection.right : ArrowDirection.left;
      final cells = dir == ArrowDirection.right
          ? [GridPoint(r, 0), GridPoint(r, spec.cols - 1)]
          : [GridPoint(r, spec.cols - 1), GridPoint(r, 0)];
      // Build full contiguous row.
      final fullCells = <GridPoint>[];
      if (dir == ArrowDirection.right) {
        for (int c = 0; c < spec.cols; c++) {
          fullCells.add(GridPoint(r, c));
        }
      } else {
        for (int c = spec.cols - 1; c >= 0; c--) {
          fullCells.add(GridPoint(r, c));
        }
      }
      if (cells.length >= 2) {
        arrows.add(ArrowEntity(id: id++, cells: fullCells, direction: dir));
      }
    }
    return ArrowLevel(
      levelNumber: levelNumber,
      rows: spec.rows,
      cols: spec.cols,
      seed: seed,
      arrows: arrows,
      dependencyWaves: 1,
    );
  }
}

class _WalkOption {
  final GridPoint point;
  final ArrowDirection dir;
  final bool isBend;
  final int score;

  const _WalkOption({
    required this.point,
    required this.dir,
    required this.isBend,
    required this.score,
  });
}
