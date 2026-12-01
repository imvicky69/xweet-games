import 'package:flutter/foundation.dart';
import 'package:xweet_games/core/services/storage_service.dart';

import '../models/arrow_entity.dart';
import '../models/arrow_escape_state.dart';
import '../models/arrow_level.dart';
import '../models/grid_point.dart';
import 'arrow_collision_engine.dart';
import 'arrow_level_generator.dart';

enum ArrowTapResultType {
  empty,
  exited,
  blocked,
}

class ArrowTapOutcome {
  final ArrowTapResultType type;
  final ArrowEntity? arrow;
  final int? blockerArrowId;
  final bool levelCompleted;
  final int? remainingLives;
  final bool outOfLives;

  const ArrowTapOutcome.empty()
      : type = ArrowTapResultType.empty,
        arrow = null,
        blockerArrowId = null,
        levelCompleted = false,
        remainingLives = null,
        outOfLives = false;

  const ArrowTapOutcome.exited({
    required this.arrow,
    required this.levelCompleted,
  }) : type = ArrowTapResultType.exited,
       blockerArrowId = null,
       remainingLives = null,
       outOfLives = false;

  const ArrowTapOutcome.blocked({
    required this.arrow,
    required this.blockerArrowId,
    required this.remainingLives,
    required this.outOfLives,
  }) : type = ArrowTapResultType.blocked,
       levelCompleted = false;
}

/// Manages Arrow Escape puzzle state, move validation, hints, and local persistence.
class ArrowEscapeController extends ChangeNotifier {
  final bool persistProgress;

  ArrowEscapeState? _state;
  int _highestUnlockedLevel = 1;
  Future<void> _pendingPersistence = Future<void>.value();

  ArrowEscapeController({this.persistProgress = true});

  ArrowEscapeState? get state => _state;
  int get highestUnlockedLevel => _highestUnlockedLevel;
  Future<void> get pendingPersistence => _pendingPersistence;

  void _enqueuePersistence(Future<void> Function() task) {
    _pendingPersistence = _pendingPersistence.then((_) => task());
  }

  void init({int? initialLevelNumber, ArrowLevel? customLevel}) {
    if (customLevel != null) {
      _state = ArrowEscapeState(
        level: customLevel,
        clearedArrowIds: const {},
      );
      _highestUnlockedLevel = customLevel.levelNumber;
      notifyListeners();
      return;
    }

    if (persistProgress) {
      final storage = StorageService.instance;
      _highestUnlockedLevel = storage.arrowEscapeHighestLevel;
      final targetLevel = initialLevelNumber ?? storage.arrowEscapeCurrentLevel;
      final level = ArrowLevelGenerator.generateLevel(targetLevel);

      Set<int> restoredCleared = {};
      int restoredMoves = 0;
      int restoredLives = ArrowEscapeState.maxLives;
      if (initialLevelNumber == null ||
          initialLevelNumber == storage.arrowEscapeCurrentLevel) {
        final savedCleared = storage.getArrowEscapeClearedIds();
        final validIds = level.arrows.map((a) => a.id).toSet();
        final filtered = savedCleared.where(validIds.contains).toSet();
        if (filtered.length < level.arrows.length) {
          restoredCleared = filtered;
          restoredMoves = storage.arrowEscapeActiveMoves;
          restoredLives = storage.arrowEscapeActiveLives.clamp(
            0,
            ArrowEscapeState.maxLives,
          );
        }
      }

      _state = ArrowEscapeState(
        level: level,
        clearedArrowIds: restoredCleared,
        moves: restoredMoves,
        lives: restoredLives,
      );
      if (initialLevelNumber != null &&
          initialLevelNumber != storage.arrowEscapeCurrentLevel) {
        _enqueuePersistence(
          () => storage.saveArrowEscapeProgress(
            currentLevel: targetLevel,
            clearedArrowIds: restoredCleared,
            moves: restoredMoves,
            lives: restoredLives,
          ),
        );
      }
    } else {
      final targetLevel = initialLevelNumber ?? 1;
      _highestUnlockedLevel = targetLevel;
      final level = ArrowLevelGenerator.generateLevel(targetLevel);
      _state = ArrowEscapeState(
        level: level,
        clearedArrowIds: const {},
      );
    }
    notifyListeners();
  }

  ArrowEntity? activeArrowAt(GridPoint point) {
    final s = _state;
    if (s == null) return null;
    for (final arrow in s.activeArrows) {
      if (arrow.occupies(point)) return arrow;
    }
    return null;
  }

  /// Handles tapping an arrow by grid coordinate.
  ArrowTapOutcome tapCell(GridPoint point) {
    final arrow = activeArrowAt(point);
    if (arrow == null) {
      return const ArrowTapOutcome.empty();
    }
    return tapArrow(arrow.id);
  }

  /// Handles tapping a specific active arrow by [arrowId].
  ArrowTapOutcome tapArrow(int arrowId) {
    final s = _state;
    if (s == null || s.isCompleted || s.isFailed) {
      return const ArrowTapOutcome.empty();
    }
    if (s.clearedArrowIds.contains(arrowId)) {
      return const ArrowTapOutcome.empty();
    }

    final arrow = s.level.arrowById(arrowId);
    if (arrow == null) {
      return const ArrowTapOutcome.empty();
    }

    final active = s.activeArrows;
    final occupancy = ArrowCollisionEngine.buildOccupancyGrid(
      s.level.rows,
      s.level.cols,
      active,
    );
    final collision = ArrowCollisionEngine.checkArrowExit(
      arrow,
      occupancy,
      s.level.rows,
      s.level.cols,
    );

    if (collision.isBlocked) {
      final nextLives = (s.lives - 1).clamp(0, ArrowEscapeState.maxLives);
      _state = s.copyWith(lives: nextLives);
      if (persistProgress) {
        _enqueuePersistence(
          () => StorageService.instance.saveArrowEscapeProgress(
            currentLevel: s.level.levelNumber,
            clearedArrowIds: s.clearedArrowIds,
            moves: s.moves,
            lives: nextLives,
          ),
        );
      }
      notifyListeners();
      return ArrowTapOutcome.blocked(
        arrow: arrow,
        blockerArrowId: collision.blockerArrowId,
        remainingLives: nextLives,
        outOfLives: nextLives <= 0,
      );
    }

    final nextCleared = Set<int>.from(s.clearedArrowIds)..add(arrow.id);
    final nextMoves = s.moves + 1;
    final nextState = s.copyWith(
      clearedArrowIds: nextCleared,
      moves: nextMoves,
      clearHint: true,
    );
    _state = nextState;

    if (persistProgress) {
      if (nextState.isCompleted) {
        final nextLevel = s.level.levelNumber + 1;
        if (nextLevel > _highestUnlockedLevel) {
          _highestUnlockedLevel = nextLevel;
        }
        _enqueuePersistence(
          () => StorageService.instance.recordArrowEscapeLevelCompleted(
            completedLevel: s.level.levelNumber,
          ),
        );
      } else {
        _enqueuePersistence(
          () => StorageService.instance.saveArrowEscapeProgress(
            currentLevel: s.level.levelNumber,
            clearedArrowIds: nextCleared,
            moves: nextMoves,
            lives: nextState.lives,
          ),
        );
      }
    } else if (nextState.isCompleted) {
      final nextLevel = s.level.levelNumber + 1;
      if (nextLevel > _highestUnlockedLevel) {
        _highestUnlockedLevel = nextLevel;
      }
    }

    notifyListeners();
    return ArrowTapOutcome.exited(
      arrow: arrow,
      levelCompleted: nextState.isCompleted,
    );
  }

  /// Highlights an unblocked arrow using the solver hint heuristic.
  int? requestHint() {
    final s = _state;
    if (s == null || s.isCompleted || s.isFailed) return null;

    final hintedId = ArrowCollisionEngine.suggestHintArrowId(
      s.level,
      s.clearedArrowIds,
    );
    if (hintedId == null) return null;

    _state = s.copyWith(
      hintedArrowId: hintedId,
      hintsUsed: s.hintedArrowId == hintedId ? s.hintsUsed : s.hintsUsed + 1,
    );
    notifyListeners();
    return hintedId;
  }

  void restartLevel() {
    final s = _state;
    if (s == null) return;
    _state = ArrowEscapeState(
      level: s.level,
      clearedArrowIds: const {},
      moves: 0,
      lives: ArrowEscapeState.maxLives,
    );
    if (persistProgress) {
      _enqueuePersistence(
        () => StorageService.instance.saveArrowEscapeProgress(
          currentLevel: s.level.levelNumber,
          clearedArrowIds: const {},
          moves: 0,
          lives: ArrowEscapeState.maxLives,
        ),
      );
    }
    notifyListeners();
  }

  void loadLevel(int levelNumber) {
    final safeLevel = levelNumber < 1 ? 1 : levelNumber;
    final level = ArrowLevelGenerator.generateLevel(safeLevel);
    _state = ArrowEscapeState(
      level: level,
      clearedArrowIds: const {},
      moves: 0,
      lives: ArrowEscapeState.maxLives,
    );
    if (persistProgress) {
      _enqueuePersistence(
        () => StorageService.instance.saveArrowEscapeProgress(
          currentLevel: safeLevel,
          clearedArrowIds: const {},
          moves: 0,
          lives: ArrowEscapeState.maxLives,
        ),
      );
    }
    notifyListeners();
  }

  void nextLevel() {
    final current = _state?.level.levelNumber ?? 0;
    loadLevel(current + 1);
  }
}
