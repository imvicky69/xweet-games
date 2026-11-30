import 'bingo_board.dart';
import 'bingo_line.dart';

/// Lifecycle phase of a Bingo match.
enum BingoMatchPhase {
  setup,
  playing,
  finished,
}

/// Validation / state-rejection reasons for engine commands.
enum BingoMoveError {
  none,
  matchNotActive,
  matchAlreadyFinished,
  notPlayersTurn,
  invalidNumber,
  numberAlreadyCalled,
  playerNotFound,
  invalidBoard,
  alreadyReady,
}

/// Public, opponent-safe progress summary for a single player.
///
/// Intentionally excludes the player's secret 5x5 number layout so public state
/// can be safely broadcast in future online multiplayer matches.
class BingoPublicPlayerProgress {
  final String playerId;
  final String displayName;
  final bool isReady;
  final int completedLineCount;
  final int bingoLettersUnlocked;
  final bool isBot;

  const BingoPublicPlayerProgress({
    required this.playerId,
    required this.displayName,
    required this.isReady,
    required this.completedLineCount,
    required this.bingoLettersUnlocked,
    this.isBot = false,
  });

  bool get hasBingo => completedLineCount >= BingoBoard.linesToWin;

  BingoPublicPlayerProgress copyWith({
    String? displayName,
    bool? isReady,
    int? completedLineCount,
    int? bingoLettersUnlocked,
    bool? isBot,
  }) {
    return BingoPublicPlayerProgress(
      playerId: playerId,
      displayName: displayName ?? this.displayName,
      isReady: isReady ?? this.isReady,
      completedLineCount: completedLineCount ?? this.completedLineCount,
      bingoLettersUnlocked: bingoLettersUnlocked ?? this.bingoLettersUnlocked,
      isBot: isBot ?? this.isBot,
    );
  }

  Map<String, dynamic> toJson() => {
        'playerId': playerId,
        'displayName': displayName,
        'isReady': isReady,
        'completedLineCount': completedLineCount,
        'bingoLettersUnlocked': bingoLettersUnlocked,
        'isBot': isBot,
      };

  factory BingoPublicPlayerProgress.fromJson(Map<String, dynamic> json) {
    return BingoPublicPlayerProgress(
      playerId: json['playerId'] as String,
      displayName: json['displayName'] as String,
      isReady: json['isReady'] as bool,
      completedLineCount: (json['completedLineCount'] as num).toInt(),
      bingoLettersUnlocked: (json['bingoLettersUnlocked'] as num).toInt(),
      isBot: (json['isBot'] as bool?) ?? false,
    );
  }
}

/// Final outcome summary when a Bingo match finishes.
class BingoMatchResult {
  final String? winnerId;
  final bool isDraw;
  final int totalTurns;
  final int winningNumber;

  const BingoMatchResult({
    required this.winnerId,
    required this.isDraw,
    required this.totalTurns,
    required this.winningNumber,
  });

  Map<String, dynamic> toJson() => {
        'winnerId': winnerId,
        'isDraw': isDraw,
        'totalTurns': totalTurns,
        'winningNumber': winningNumber,
      };

  factory BingoMatchResult.fromJson(Map<String, dynamic> json) {
    return BingoMatchResult(
      winnerId: json['winnerId'] as String?,
      isDraw: json['isDraw'] as bool,
      totalTurns: (json['totalTurns'] as num).toInt(),
      winningNumber: (json['winningNumber'] as num).toInt(),
    );
  }
}

/// Public record of a single turn's number call and any lines unlocked on that move.
class BingoCallRecord {
  final int turnNumber;
  final String playerId;
  final int number;
  final Map<String, int> linesUnlockedByPlayer;

  BingoCallRecord({
    required this.turnNumber,
    required this.playerId,
    required this.number,
    Map<String, int> linesUnlockedByPlayer = const {},
  }) : linesUnlockedByPlayer = Map<String, int>.unmodifiable(linesUnlockedByPlayer);

  Map<String, dynamic> toJson() => {
        'turnNumber': turnNumber,
        'playerId': playerId,
        'number': number,
        'linesUnlockedByPlayer': linesUnlockedByPlayer,
      };

  factory BingoCallRecord.fromJson(Map<String, dynamic> json) {
    final rawUnlocked = json['linesUnlockedByPlayer'] as Map<String, dynamic>? ?? const {};
    return BingoCallRecord(
      turnNumber: (json['turnNumber'] as num).toInt(),
      playerId: json['playerId'] as String,
      number: (json['number'] as num).toInt(),
      linesUnlockedByPlayer: rawUnlocked.map(
        (k, v) => MapEntry(k, (v as num).toInt()),
      ),
    );
  }
}

/// Public match state visible to both players and spectators without leaking boards.
class BingoPublicMatchState {
  final String matchId;
  final BingoMatchPhase phase;
  final List<String> playerOrder;
  final String startingPlayerId;
  final String currentTurnPlayerId;
  final List<int> calledNumbers;
  final List<BingoCallRecord> callHistory;
  final Map<String, BingoPublicPlayerProgress> players;
  final BingoMatchResult? result;

  BingoPublicMatchState({
    required this.matchId,
    required this.phase,
    required List<String> playerOrder,
    required this.startingPlayerId,
    required this.currentTurnPlayerId,
    required List<int> calledNumbers,
    List<BingoCallRecord> callHistory = const [],
    required Map<String, BingoPublicPlayerProgress> players,
    this.result,
  })  : playerOrder = List<String>.unmodifiable(playerOrder),
        calledNumbers = List<int>.unmodifiable(calledNumbers),
        callHistory = List<BingoCallRecord>.unmodifiable(callHistory),
        players = Map<String, BingoPublicPlayerProgress>.unmodifiable(players);

  int? get lastCalledNumber => calledNumbers.isEmpty ? null : calledNumbers.last;
  int get turnCount => calledNumbers.length;
  bool get isFinished => phase == BingoMatchPhase.finished;

  BingoPublicPlayerProgress? playerById(String playerId) => players[playerId];

  BingoPublicPlayerProgress? opponentOf(String playerId) {
    for (final id in playerOrder) {
      if (id != playerId) return players[id];
    }
    return null;
  }

  BingoPublicMatchState copyWith({
    BingoMatchPhase? phase,
    String? startingPlayerId,
    String? currentTurnPlayerId,
    List<int>? calledNumbers,
    List<BingoCallRecord>? callHistory,
    Map<String, BingoPublicPlayerProgress>? players,
    BingoMatchResult? result,
    bool clearResult = false,
  }) {
    return BingoPublicMatchState(
      matchId: matchId,
      phase: phase ?? this.phase,
      playerOrder: playerOrder,
      startingPlayerId: startingPlayerId ?? this.startingPlayerId,
      currentTurnPlayerId: currentTurnPlayerId ?? this.currentTurnPlayerId,
      calledNumbers: calledNumbers ?? this.calledNumbers,
      callHistory: callHistory ?? this.callHistory,
      players: players ?? this.players,
      result: clearResult ? null : (result ?? this.result),
    );
  }

  Map<String, dynamic> toJson() => {
        'matchId': matchId,
        'phase': phase.name,
        'playerOrder': playerOrder,
        'startingPlayerId': startingPlayerId,
        'currentTurnPlayerId': currentTurnPlayerId,
        'calledNumbers': calledNumbers,
        'callHistory': callHistory.map((c) => c.toJson()).toList(),
        'players': players.map((k, v) => MapEntry(k, v.toJson())),
        'result': result?.toJson(),
      };

  factory BingoPublicMatchState.fromJson(Map<String, dynamic> json) {
    final rawPlayers = json['players'] as Map<String, dynamic>;
    final parsedPlayers = rawPlayers.map(
      (k, v) => MapEntry(
        k,
        BingoPublicPlayerProgress.fromJson(v as Map<String, dynamic>),
      ),
    );
    final rawHistory = json['callHistory'] as List? ?? const [];

    return BingoPublicMatchState(
      matchId: json['matchId'] as String,
      phase: BingoMatchPhase.values.byName(json['phase'] as String),
      playerOrder: (json['playerOrder'] as List).cast<String>(),
      startingPlayerId: json['startingPlayerId'] as String,
      currentTurnPlayerId: json['currentTurnPlayerId'] as String,
      calledNumbers:
          (json['calledNumbers'] as List).map((e) => (e as num).toInt()).toList(),
      callHistory: rawHistory
          .map((e) => BingoCallRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      players: parsedPlayers,
      result: json['result'] == null
          ? null
          : BingoMatchResult.fromJson(json['result'] as Map<String, dynamic>),
    );
  }
}

/// Private board state belonging exclusively to one player.
class BingoPrivateBoardState {
  final String playerId;
  final BingoBoard board;
  final List<BingoLine> completedLines;

  BingoPrivateBoardState({
    required this.playerId,
    required this.board,
    required List<BingoLine> completedLines,
  }) : completedLines = List<BingoLine>.unmodifiable(completedLines);

  Set<int> get completedCellIndices =>
      BingoLineDetector.completedCellIndices(completedLines);

  Map<String, dynamic> toJson() => {
        'playerId': playerId,
        'board': board.toJson(),
        'completedLines': completedLines.map((l) => l.toJson()).toList(),
      };

  factory BingoPrivateBoardState.fromJson(Map<String, dynamic> json) {
    return BingoPrivateBoardState(
      playerId: json['playerId'] as String,
      board: BingoBoard.fromJson(json['board'] as Map<String, dynamic>),
      completedLines: (json['completedLines'] as List)
          .map((e) => BingoLine.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Scoped client projection combining public match info with only one player's private board.
class BingoPlayerView {
  final String viewerPlayerId;
  final BingoPublicMatchState publicState;
  final BingoPrivateBoardState? myBoard;

  const BingoPlayerView({
    required this.viewerPlayerId,
    required this.publicState,
    required this.myBoard,
  });

  BingoPublicPlayerProgress? get me => publicState.playerById(viewerPlayerId);
  BingoPublicPlayerProgress? get opponent => publicState.opponentOf(viewerPlayerId);
  bool get isMyTurn =>
      publicState.phase == BingoMatchPhase.playing &&
      publicState.currentTurnPlayerId == viewerPlayerId;
}

/// Authoritative match state separating public state from private player boards.
class BingoMatchState {
  final BingoPublicMatchState publicState;
  final Map<String, BingoBoard> privateBoards;

  BingoMatchState({
    required this.publicState,
    required Map<String, BingoBoard> privateBoards,
  }) : privateBoards = Map<String, BingoBoard>.unmodifiable(privateBoards);

  /// Projects a safe view for [playerId] containing only their own private board.
  BingoPlayerView viewFor(String playerId) {
    final board = privateBoards[playerId];
    final calledSet = publicState.calledNumbers.toSet();
    final privateState = board == null
        ? null
        : BingoPrivateBoardState(
            playerId: playerId,
            board: board,
            completedLines: BingoLineDetector.detectCompletedLines(board, calledSet),
          );

    return BingoPlayerView(
      viewerPlayerId: playerId,
      publicState: publicState,
      myBoard: privateState,
    );
  }

  /// Reveals all players' boards only after the match has finished.
  Map<String, BingoPrivateBoardState> revealAllBoardsForFinishedMatch() {
    if (!publicState.isFinished) {
      throw StateError('Opponent boards cannot be revealed before match completion.');
    }
    final calledSet = publicState.calledNumbers.toSet();
    final revealed = <String, BingoPrivateBoardState>{};
    for (final id in publicState.playerOrder) {
      final board = privateBoards[id];
      if (board == null) continue;
      revealed[id] = BingoPrivateBoardState(
        playerId: id,
        board: board,
        completedLines: BingoLineDetector.detectCompletedLines(board, calledSet),
      );
    }
    return Map<String, BingoPrivateBoardState>.unmodifiable(revealed);
  }

  BingoMatchState copyWith({
    BingoPublicMatchState? publicState,
    Map<String, BingoBoard>? privateBoards,
  }) {
    return BingoMatchState(
      publicState: publicState ?? this.publicState,
      privateBoards: privateBoards ?? this.privateBoards,
    );
  }

  Map<String, dynamic> toJson() => {
        'publicState': publicState.toJson(),
        'privateBoards': privateBoards.map((k, v) => MapEntry(k, v.toJson())),
      };

  factory BingoMatchState.fromJson(Map<String, dynamic> json) {
    final rawBoards = json['privateBoards'] as Map<String, dynamic>;
    final parsedBoards = rawBoards.map(
      (k, v) => MapEntry(k, BingoBoard.fromJson(v as Map<String, dynamic>)),
    );

    return BingoMatchState(
      publicState:
          BingoPublicMatchState.fromJson(json['publicState'] as Map<String, dynamic>),
      privateBoards: parsedBoards,
    );
  }
}

/// Result of attempting a command against [BingoEngine].
class BingoMoveOutcome {
  final bool isSuccess;
  final BingoMoveError error;
  final String? errorMessage;
  final BingoMatchState state;
  final int? calledNumber;
  final Map<String, List<BingoLine>> newlyCompletedLinesByPlayer;

  BingoMoveOutcome._({
    required this.isSuccess,
    required this.error,
    this.errorMessage,
    required this.state,
    this.calledNumber,
    Map<String, List<BingoLine>>? newlyCompletedLinesByPlayer,
  }) : newlyCompletedLinesByPlayer = Map<String, List<BingoLine>>.unmodifiable(
          newlyCompletedLinesByPlayer ?? const {},
        );

  factory BingoMoveOutcome.success({
    required BingoMatchState state,
    int? calledNumber,
    Map<String, List<BingoLine>> newlyCompletedLinesByPlayer = const {},
  }) {
    return BingoMoveOutcome._(
      isSuccess: true,
      error: BingoMoveError.none,
      state: state,
      calledNumber: calledNumber,
      newlyCompletedLinesByPlayer: newlyCompletedLinesByPlayer,
    );
  }

  factory BingoMoveOutcome.failure({
    required BingoMoveError error,
    required String message,
    required BingoMatchState state,
  }) {
    return BingoMoveOutcome._(
      isSuccess: false,
      error: error,
      errorMessage: message,
      state: state,
    );
  }
}
