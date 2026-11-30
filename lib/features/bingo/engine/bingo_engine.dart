import 'dart:math';

import 'bingo_board.dart';
import 'bingo_line.dart';
import 'bingo_models.dart';

/// Pure Dart game engine governing 2-player 5x5 number Bingo.
///
/// All operations are deterministic and return immutable [BingoMatchState]
/// snapshots via [BingoMoveOutcome], with zero Flutter/UI/network dependencies.
class BingoEngine {
  static const String defaultPlayer1Id = 'p1';
  static const String defaultPlayer2Id = 'p2';

  const BingoEngine();

  /// Creates a new match in [BingoMatchPhase.setup].
  BingoMatchState createMatch({
    String? matchId,
    String player1Id = defaultPlayer1Id,
    String player1Name = 'Player 1',
    String player2Id = defaultPlayer2Id,
    String player2Name = 'Player 2',
    bool player1IsBot = false,
    bool player2IsBot = false,
    String? startingPlayerId,
  }) {
    if (player1Id == player2Id) {
      throw ArgumentError('Player IDs must be distinct.');
    }

    final starter = startingPlayerId ?? player1Id;
    if (starter != player1Id && starter != player2Id) {
      throw ArgumentError('startingPlayerId must match one of the two players.');
    }

    final players = <String, BingoPublicPlayerProgress>{
      player1Id: BingoPublicPlayerProgress(
        playerId: player1Id,
        displayName: player1Name.trim().isEmpty ? 'Player 1' : player1Name.trim(),
        isReady: false,
        completedLineCount: 0,
        bingoLettersUnlocked: 0,
        isBot: player1IsBot,
      ),
      player2Id: BingoPublicPlayerProgress(
        playerId: player2Id,
        displayName: player2Name.trim().isEmpty ? 'Player 2' : player2Name.trim(),
        isReady: false,
        completedLineCount: 0,
        bingoLettersUnlocked: 0,
        isBot: player2IsBot,
      ),
    };

    return BingoMatchState(
      publicState: BingoPublicMatchState(
        matchId: matchId ?? 'local_${DateTime.now().millisecondsSinceEpoch}',
        phase: BingoMatchPhase.setup,
        playerOrder: [player1Id, player2Id],
        startingPlayerId: starter,
        currentTurnPlayerId: starter,
        calledNumbers: const [],
        players: players,
      ),
      privateBoards: const {},
    );
  }

  /// Registers or locks [board] for [playerId] during [BingoMatchPhase.setup].
  ///
  /// Transitions the match to [BingoMatchPhase.playing] once both players are ready.
  BingoMoveOutcome submitPlayerBoard(
    BingoMatchState state, {
    required String playerId,
    required BingoBoard board,
  }) {
    final public = state.publicState;
    if (public.phase != BingoMatchPhase.setup) {
      return BingoMoveOutcome.failure(
        error: public.isFinished
            ? BingoMoveError.matchAlreadyFinished
            : BingoMoveError.matchNotActive,
        message: 'Boards can only be submitted during setup.',
        state: state,
      );
    }

    final player = public.players[playerId];
    if (player == null) {
      return BingoMoveOutcome.failure(
        error: BingoMoveError.playerNotFound,
        message: 'Unknown player: $playerId',
        state: state,
      );
    }

    if (player.isReady) {
      return BingoMoveOutcome.failure(
        error: BingoMoveError.alreadyReady,
        message: '${player.displayName} has already locked their board.',
        state: state,
      );
    }

    final validation = BingoBoard.validate(board.cells);
    if (!validation.isValid) {
      return BingoMoveOutcome.failure(
        error: BingoMoveError.invalidBoard,
        message: validation.errorMessage ?? 'Invalid board.',
        state: state,
      );
    }

    final nextBoards = Map<String, BingoBoard>.from(state.privateBoards)
      ..[playerId] = board;
    final nextPlayers = Map<String, BingoPublicPlayerProgress>.from(public.players)
      ..[playerId] = player.copyWith(isReady: true);

    final bothReady = public.playerOrder.every(
      (id) => nextPlayers[id]?.isReady == true && nextBoards.containsKey(id),
    );

    final nextPublic = public.copyWith(
      phase: bothReady ? BingoMatchPhase.playing : BingoMatchPhase.setup,
      currentTurnPlayerId: public.startingPlayerId,
      players: nextPlayers,
    );

    return BingoMoveOutcome.success(
      state: state.copyWith(
        publicState: nextPublic,
        privateBoards: nextBoards,
      ),
    );
  }

  /// Calls [number] (1..25) on behalf of [playerId], crossing it out on both boards.
  BingoMoveOutcome callNumber(
    BingoMatchState state, {
    required String playerId,
    required int number,
  }) {
    final public = state.publicState;

    if (public.phase == BingoMatchPhase.finished) {
      return BingoMoveOutcome.failure(
        error: BingoMoveError.matchAlreadyFinished,
        message: 'Match is already finished.',
        state: state,
      );
    }

    if (public.phase != BingoMatchPhase.playing) {
      return BingoMoveOutcome.failure(
        error: BingoMoveError.matchNotActive,
        message: 'Match has not started yet.',
        state: state,
      );
    }

    if (!public.players.containsKey(playerId)) {
      return BingoMoveOutcome.failure(
        error: BingoMoveError.playerNotFound,
        message: 'Unknown player: $playerId',
        state: state,
      );
    }

    if (public.currentTurnPlayerId != playerId) {
      return BingoMoveOutcome.failure(
        error: BingoMoveError.notPlayersTurn,
        message: 'It is not ${public.players[playerId]!.displayName}\'s turn.',
        state: state,
      );
    }

    if (number < BingoBoard.minNumber || number > BingoBoard.maxNumber) {
      return BingoMoveOutcome.failure(
        error: BingoMoveError.invalidNumber,
        message: 'Number must be between ${BingoBoard.minNumber} and ${BingoBoard.maxNumber}.',
        state: state,
      );
    }

    if (public.calledNumbers.contains(number)) {
      return BingoMoveOutcome.failure(
        error: BingoMoveError.numberAlreadyCalled,
        message: 'Number $number has already been called.',
        state: state,
      );
    }

    final previousCalledSet = public.calledNumbers.toSet();
    final updatedCalledList = List<int>.from(public.calledNumbers)..add(number);
    final updatedCalledSet = updatedCalledList.toSet();

    final updatedPlayers = Map<String, BingoPublicPlayerProgress>.from(public.players);
    final newlyCompletedByPlayer = <String, List<BingoLine>>{};
    final bingoWinners = <String>[];

    for (final id in public.playerOrder) {
      final board = state.privateBoards[id];
      if (board == null) continue;

      final beforeLines = BingoLineDetector.detectCompletedLines(board, previousCalledSet);
      final afterLines = BingoLineDetector.detectCompletedLines(board, updatedCalledSet);
      final gained = BingoLineDetector.newlyCompletedLines(
        before: beforeLines,
        after: afterLines,
      );
      if (gained.isNotEmpty) {
        newlyCompletedByPlayer[id] = gained;
      }

      final lineCount = afterLines.length;
      final letters = min(BingoBoard.linesToWin, lineCount);
      updatedPlayers[id] = updatedPlayers[id]!.copyWith(
        completedLineCount: lineCount,
        bingoLettersUnlocked: letters,
      );

      if (lineCount >= BingoBoard.linesToWin) {
        bingoWinners.add(id);
      }
    }

    BingoMatchPhase nextPhase = BingoMatchPhase.playing;
    BingoMatchResult? matchResult;
    String nextTurnPlayerId = _otherPlayerId(public.playerOrder, playerId);

    if (bingoWinners.length >= 2) {
      nextPhase = BingoMatchPhase.finished;
      nextTurnPlayerId = playerId;
      matchResult = BingoMatchResult(
        winnerId: null,
        isDraw: true,
        totalTurns: updatedCalledList.length,
        winningNumber: number,
      );
    } else if (bingoWinners.length == 1) {
      nextPhase = BingoMatchPhase.finished;
      nextTurnPlayerId = playerId;
      matchResult = BingoMatchResult(
        winnerId: bingoWinners.first,
        isDraw: false,
        totalTurns: updatedCalledList.length,
        winningNumber: number,
      );
    }

    final callRecord = BingoCallRecord(
      turnNumber: updatedCalledList.length,
      playerId: playerId,
      number: number,
      linesUnlockedByPlayer: newlyCompletedByPlayer.map(
        (k, v) => MapEntry(k, v.length),
      ),
    );
    final updatedHistory = List<BingoCallRecord>.from(public.callHistory)
      ..add(callRecord);

    final nextPublic = public.copyWith(
      phase: nextPhase,
      currentTurnPlayerId: nextTurnPlayerId,
      calledNumbers: updatedCalledList,
      callHistory: updatedHistory,
      players: updatedPlayers,
      result: matchResult,
    );

    return BingoMoveOutcome.success(
      state: state.copyWith(publicState: nextPublic),
      calledNumber: number,
      newlyCompletedLinesByPlayer: newlyCompletedByPlayer,
    );
  }

  /// Resets the match back to [BingoMatchPhase.setup] for a fresh rematch.
  BingoMatchState resetForRematch(
    BingoMatchState state, {
    bool alternateStarter = true,
    String? nextMatchId,
  }) {
    final public = state.publicState;
    final nextStarter = alternateStarter
        ? _otherPlayerId(public.playerOrder, public.startingPlayerId)
        : public.startingPlayerId;

    final resetPlayers = public.players.map(
      (id, progress) => MapEntry(
        id,
        progress.copyWith(
          isReady: false,
          completedLineCount: 0,
          bingoLettersUnlocked: 0,
        ),
      ),
    );

    return BingoMatchState(
      publicState: BingoPublicMatchState(
        matchId: nextMatchId ?? 'local_${DateTime.now().millisecondsSinceEpoch}',
        phase: BingoMatchPhase.setup,
        playerOrder: public.playerOrder,
        startingPlayerId: nextStarter,
        currentTurnPlayerId: nextStarter,
        calledNumbers: const [],
        players: resetPlayers,
      ),
      privateBoards: const {},
    );
  }

  String _otherPlayerId(List<String> order, String currentId) {
    for (final id in order) {
      if (id != currentId) return id;
    }
    return currentId;
  }
}
