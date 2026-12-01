import 'package:flutter/foundation.dart';
import 'arrow_entity.dart';
import 'arrow_level.dart';

/// Immutable snapshot of an in-progress Arrow Escape level.
@immutable
class ArrowEscapeState {
  static const int maxLives = 4;

  final ArrowLevel level;
  final Set<int> clearedArrowIds;
  final int moves;
  final int lives;
  final int? hintedArrowId;
  final int hintsUsed;

  ArrowEscapeState({
    required this.level,
    required Set<int> clearedArrowIds,
    this.moves = 0,
    this.lives = maxLives,
    this.hintedArrowId,
    this.hintsUsed = 0,
  }) : clearedArrowIds = Set<int>.unmodifiable(clearedArrowIds);

  List<ArrowEntity> get activeArrows =>
      level.arrows.where((a) => !clearedArrowIds.contains(a.id)).toList(growable: false);

  int get remainingCount => level.arrows.length - clearedArrowIds.length;

  int get totalCount => level.arrows.length;

  bool get isCompleted => remainingCount == 0 && totalCount > 0;

  bool get isFailed => lives <= 0 && !isCompleted;

  ArrowEscapeState copyWith({
    ArrowLevel? level,
    Set<int>? clearedArrowIds,
    int? moves,
    int? lives,
    int? hintedArrowId,
    bool clearHint = false,
    int? hintsUsed,
  }) {
    return ArrowEscapeState(
      level: level ?? this.level,
      clearedArrowIds: clearedArrowIds ?? this.clearedArrowIds,
      moves: moves ?? this.moves,
      lives: lives ?? this.lives,
      hintedArrowId: clearHint ? null : (hintedArrowId ?? this.hintedArrowId),
      hintsUsed: hintsUsed ?? this.hintsUsed,
    );
  }
}
