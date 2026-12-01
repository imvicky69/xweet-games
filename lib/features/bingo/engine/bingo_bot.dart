import 'dart:math';

import 'bingo_board.dart';
import 'bingo_line.dart';
import 'bingo_models.dart';

/// Difficulty levels for the offline single-player Bingo bot.
enum BingoBotDifficulty {
  easy('Easy', 'Random uncalled numbers'),
  medium('Medium', 'Focuses on completing its own lines'),
  hard('Hard', 'Optimizes overlapping lines & winning forks');

  final String label;
  final String description;
  const BingoBotDifficulty(this.label, this.description);

  static BingoBotDifficulty fromName(String? value) {
    for (final diff in BingoBotDifficulty.values) {
      if (diff.name == value) return diff;
    }
    return BingoBotDifficulty.medium;
  }
}

/// Pure Dart offline Bingo opponent that decides moves solely from its own
/// [BingoPlayerView] — never inspecting the human player's private board.
class BingoBot {
  const BingoBot();

  /// Chooses the next uncalled number (1..25) for the bot using only [botView].
  ///
  /// Throws [StateError] if [botView.myBoard] is null or no uncalled numbers remain.
  int chooseNumber(
    BingoPlayerView botView,
    BingoBotDifficulty difficulty, {
    Random? random,
  }) {
    final myBoardState = botView.myBoard;
    if (myBoardState == null) {
      throw StateError('Bot cannot choose a number without its own board.');
    }

    final calledSet = botView.publicState.calledNumbers.toSet();
    final uncalledNumbers = <int>[
      for (final num in myBoardState.board.cells)
        if (!calledSet.contains(num)) num,
    ];

    if (uncalledNumbers.isEmpty) {
      throw StateError('No uncalled numbers remain.');
    }

    final rng = random ?? Random();

    switch (difficulty) {
      case BingoBotDifficulty.easy:
        return uncalledNumbers[rng.nextInt(uncalledNumbers.length)];

      case BingoBotDifficulty.medium:
        return _chooseMedium(
          board: myBoardState.board,
          calledSet: calledSet,
          uncalledNumbers: uncalledNumbers,
          random: rng,
        );

      case BingoBotDifficulty.hard:
        return _chooseHard(
          board: myBoardState.board,
          calledSet: calledSet,
          currentCompletedCount: myBoardState.completedLines.length,
          uncalledNumbers: uncalledNumbers,
          random: rng,
        );
    }
  }

  int _chooseMedium({
    required BingoBoard board,
    required Set<int> calledSet,
    required List<int> uncalledNumbers,
    required Random random,
  }) {
    final lineRemaining = _computeLineRemainingCounts(board, calledSet);
    int bestScore = -1;
    final topCandidates = <int>[];

    for (final candidate in uncalledNumbers) {
      final cellIndex = board.indexOfNumber(candidate);
      int score = 0;

      for (int lineIdx = 0; lineIdx < BingoLineDetector.allLines.length; lineIdx++) {
        final line = BingoLineDetector.allLines[lineIdx];
        if (!line.cellIndices.contains(cellIndex)) continue;
        final remaining = lineRemaining[lineIdx];
        if (remaining <= 0) continue;

        // Prioritize lines closest to completion.
        score += switch (remaining) {
          1 => 1000,
          2 => 120,
          3 => 30,
          4 => 8,
          _ => 2,
        };
      }

      if (score > bestScore) {
        bestScore = score;
        topCandidates
          ..clear()
          ..add(candidate);
      } else if (score == bestScore) {
        topCandidates.add(candidate);
      }
    }

    return topCandidates[random.nextInt(topCandidates.length)];
  }

  int _chooseHard({
    required BingoBoard board,
    required Set<int> calledSet,
    required int currentCompletedCount,
    required List<int> uncalledNumbers,
    required Random random,
  }) {
    final lineRemaining = _computeLineRemainingCounts(board, calledSet);
    double bestScore = -1;
    final topCandidates = <int>[];

    for (final candidate in uncalledNumbers) {
      final cellIndex = board.indexOfNumber(candidate);
      int immediateCompletions = 0;
      int oneAwayAfter = 0;
      int twoAwayAfter = 0;
      int incompleteLinesTouched = 0;
      double strategicScore = 0;

      for (int lineIdx = 0; lineIdx < BingoLineDetector.allLines.length; lineIdx++) {
        final remainingBefore = lineRemaining[lineIdx];
        if (remainingBefore <= 0) continue;

        final line = BingoLineDetector.allLines[lineIdx];
        if (line.cellIndices.contains(cellIndex)) {
          incompleteLinesTouched++;
          final remainingAfter = remainingBefore - 1;
          if (remainingAfter == 0) {
            immediateCompletions++;
            strategicScore += 500;
          } else if (remainingAfter == 1) {
            oneAwayAfter++;
            strategicScore += 140;
          } else if (remainingAfter == 2) {
            twoAwayAfter++;
            strategicScore += 35;
          } else if (remainingAfter == 3) {
            strategicScore += 10;
          } else {
            strategicScore += 3;
          }
        } else {
          // Existing threats still count toward future winning paths.
          if (remainingBefore == 1) {
            oneAwayAfter++;
          } else if (remainingBefore == 2) {
            twoAwayAfter++;
          }
        }
      }

      // Immediate 5-line Bingo victory always dominates.
      final totalLinesAfter = currentCompletedCount + immediateCompletions;
      if (totalLinesAfter >= BingoBoard.linesToWin) {
        strategicScore += 100000 + totalLinesAfter * 1000;
      }

      // Bonus for multi-line intersections and creating simultaneous 1-away forks.
      if (incompleteLinesTouched >= 2) {
        strategicScore += incompleteLinesTouched * 18;
      }
      if (oneAwayAfter >= 2) {
        strategicScore += oneAwayAfter * 45;
      }
      strategicScore += twoAwayAfter * 6;

      if (strategicScore > bestScore) {
        bestScore = strategicScore;
        topCandidates
          ..clear()
          ..add(candidate);
      } else if (strategicScore == bestScore) {
        topCandidates.add(candidate);
      }
    }

    return topCandidates[random.nextInt(topCandidates.length)];
  }

  List<int> _computeLineRemainingCounts(BingoBoard board, Set<int> calledSet) {
    return List<int>.generate(BingoLineDetector.allLines.length, (i) {
      final line = BingoLineDetector.allLines[i];
      int remaining = 0;
      for (final cellIndex in line.cellIndices) {
        if (!calledSet.contains(board.cells[cellIndex])) {
          remaining++;
        }
      }
      return remaining;
    });
  }
}
