import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../engine/bingo_engine_library.dart';

/// Play mode for an offline Bingo match.
enum BingoMatchMode {
  passAndPlay,
  vsBot,
}

/// UI state controller orchestrating 2P pass-and-play and single-player bot Bingo matches.
class BingoGameController extends ChangeNotifier {
  final BingoEngine _engine;
  final BingoBot _bot;
  final BingoMatchMode mode;
  final BingoBotDifficulty botDifficulty;
  final Duration botThinkDelay;
  final Random _random;

  BingoMatchState _matchState;
  String _activeSetupPlayerId;
  String _viewingPlayPlayerId;
  bool _isSetupHandoverVisible = false;
  bool _isPlayHandoverVisible = false;
  bool _awaitingTurnHandover = false;
  bool _isBotThinking = false;
  bool _disposed = false;
  Timer? _botTimer;

  List<int?> _draftCells = List<int?>.filled(BingoBoard.cellCount, null);

  int? _lastMovedNumber;
  String? _lastMoveByPlayerId;
  List<BingoLine> _lastTurnCompletedLines = const [];
  String? _statusMessage;

  BingoGameController({
    BingoEngine engine = const BingoEngine(),
    BingoBot bot = const BingoBot(),
    this.mode = BingoMatchMode.passAndPlay,
    this.botDifficulty = BingoBotDifficulty.medium,
    this.botThinkDelay = const Duration(milliseconds: 700),
    Random? random,
    String player1Name = 'Player 1',
    String player2Name = 'Player 2',
  })  : _engine = engine,
        _bot = bot,
        _random = random ?? Random(),
        _matchState = engine.createMatch(
          player1Name: player1Name,
          player2Name:
              mode == BingoMatchMode.vsBot ? 'Bot (${botDifficulty.label})' : player2Name,
          player2IsBot: mode == BingoMatchMode.vsBot,
        ),
        _activeSetupPlayerId = BingoEngine.defaultPlayer1Id,
        _viewingPlayPlayerId = BingoEngine.defaultPlayer1Id;

  bool get isBotMode => mode == BingoMatchMode.vsBot;
  BingoMatchState get matchState => _matchState;
  BingoPublicMatchState get publicState => _matchState.publicState;
  BingoMatchPhase get phase => publicState.phase;

  // Setup state getters
  String get activeSetupPlayerId => _activeSetupPlayerId;
  BingoPublicPlayerProgress get activeSetupPlayer =>
      publicState.players[_activeSetupPlayerId]!;
  bool get isSetupHandoverVisible => _isSetupHandoverVisible;
  List<int?> get draftCells => List<int?>.unmodifiable(_draftCells);
  bool get canClearDraft => _draftCells.any((e) => e != null);
  BingoBoardValidation get draftValidation =>
      BingoBoard.validatePartial(_draftCells);
  bool get isDraftReady => draftValidation.isValid;
  int? get nextDraftNumber => draftValidation.nextAvailableNumber;

  // Gameplay state getters
  bool get isPlayHandoverVisible => _isPlayHandoverVisible;
  bool get awaitingTurnHandover => _awaitingTurnHandover;
  bool get isBotThinking => _isBotThinking;
  String get activePlayPlayerId => _viewingPlayPlayerId;
  String get nextTurnPlayerId => publicState.currentTurnPlayerId;
  BingoPublicPlayerProgress get nextTurnPlayer =>
      publicState.players[publicState.currentTurnPlayerId]!;
  BingoPlayerView get activePlayerView => _matchState.viewFor(_viewingPlayPlayerId);
  BingoPublicPlayerProgress get activePlayPlayer =>
      publicState.players[_viewingPlayPlayerId]!;
  BingoPublicPlayerProgress? get opponentPlayPlayer =>
      publicState.opponentOf(_viewingPlayPlayerId);
  bool get isHumanTurnInPlay =>
      phase == BingoMatchPhase.playing &&
      !_isPlayHandoverVisible &&
      !_awaitingTurnHandover &&
      !_isBotThinking &&
      !isFinished &&
      (!isBotMode || publicState.currentTurnPlayerId == BingoEngine.defaultPlayer1Id);
  int? get lastMovedNumber => _lastMovedNumber;
  String? get lastMoveByPlayerId => _lastMoveByPlayerId;
  List<BingoLine> get lastTurnCompletedLines => _lastTurnCompletedLines;
  String? get statusMessage => _statusMessage;
  bool get isFinished => publicState.isFinished;
  Map<String, BingoPrivateBoardState>? get postMatchBoards =>
      isFinished ? _matchState.revealAllBoardsForFinishedMatch() : null;

  /// Handles tapping cell [index] (0..24) during board setup.
  ///
  /// - Tapping an empty cell places the smallest unused number (1..25).
  /// - Tapping an occupied cell removes its number without affecting other cells.
  void tapSetupCell(int index) {
    if (phase != BingoMatchPhase.setup || _isSetupHandoverVisible) return;
    if (index < 0 || index >= BingoBoard.cellCount) return;

    final updated = List<int?>.from(_draftCells);
    if (updated[index] != null) {
      updated[index] = null;
    } else {
      final nextNum = nextDraftNumber;
      if (nextNum == null) return;
      updated[index] = nextNum;
    }

    _draftCells = updated;
    _statusMessage = null;
    notifyListeners();
  }

  /// Fills the current setup draft with a valid randomized 1..25 board.
  void shuffleDraft() {
    if (phase != BingoMatchPhase.setup || _isSetupHandoverVisible) return;
    final generated = BingoBoard.generateRandom(random: _random);
    _draftCells = generated.cells.map<int?>((n) => n).toList();
    _statusMessage = null;
    notifyListeners();
  }

  /// Clears all placed numbers from the active player's setup draft.
  void clearDraft() {
    if (phase != BingoMatchPhase.setup || _isSetupHandoverVisible) return;
    if (!canClearDraft) return;
    _draftCells = List<int?>.filled(BingoBoard.cellCount, null);
    _statusMessage = null;
    notifyListeners();
  }

  /// Locks the current player's validated board and advances setup or starts match.
  bool confirmSetupBoard() {
    if (phase != BingoMatchPhase.setup || _isSetupHandoverVisible) return false;
    final validation = draftValidation;
    if (!validation.isValid) {
      _statusMessage = validation.errorMessage;
      notifyListeners();
      return false;
    }

    final board = BingoBoard.fromCells(_draftCells.cast<int>());
    final outcome = _engine.submitPlayerBoard(
      _matchState,
      playerId: _activeSetupPlayerId,
      board: board,
    );

    if (!outcome.isSuccess) {
      _statusMessage = outcome.errorMessage;
      notifyListeners();
      return false;
    }

    _matchState = outcome.state;
    _draftCells = List<int?>.filled(BingoBoard.cellCount, null);
    _statusMessage = null;

    if (isBotMode) {
      // Automatically generate a secret random board for the bot.
      final botBoard = BingoBoard.generateRandom(random: _random);
      final botSubmit = _engine.submitPlayerBoard(
        _matchState,
        playerId: BingoEngine.defaultPlayer2Id,
        board: botBoard,
      );
      _matchState = botSubmit.state;
      _isSetupHandoverVisible = false;
      _isPlayHandoverVisible = false;
      _awaitingTurnHandover = false;
      _viewingPlayPlayerId = BingoEngine.defaultPlayer1Id;
      notifyListeners();
      _scheduleBotTurnIfNeeded();
      return true;
    }

    if (_matchState.publicState.phase == BingoMatchPhase.setup) {
      _activeSetupPlayerId = BingoEngine.defaultPlayer2Id;
      _isSetupHandoverVisible = true;
    } else {
      _isSetupHandoverVisible = false;
      _viewingPlayPlayerId = _matchState.publicState.currentTurnPlayerId;
      _isPlayHandoverVisible = true;
      _awaitingTurnHandover = false;
    }

    notifyListeners();
    return true;
  }

  /// Reveals Player 2's setup grid after device handover.
  void revealSetupAfterHandover() {
    if (!_isSetupHandoverVisible) return;
    _isSetupHandoverVisible = false;
    notifyListeners();
  }

  /// Reveals the active player's gameplay board after privacy handover.
  void revealPlayBoard() {
    if (!_isPlayHandoverVisible) return;
    _isPlayHandoverVisible = false;
    _statusMessage = null;
    notifyListeners();
  }

  /// Calls [number] for the active human player during [BingoMatchPhase.playing].
  ///
  /// Rejects calls while handover is visible, awaiting handover, bot is thinking,
  /// or after match completion.
  BingoMoveOutcome? callNumber(int number) {
    if (!isHumanTurnInPlay) {
      return null;
    }

    final callerId = isBotMode ? BingoEngine.defaultPlayer1Id : _viewingPlayPlayerId;
    final outcome = _engine.callNumber(
      _matchState,
      playerId: callerId,
      number: number,
    );

    if (!outcome.isSuccess) {
      _statusMessage = outcome.errorMessage;
      notifyListeners();
      return outcome;
    }

    _matchState = outcome.state;
    _lastMovedNumber = number;
    _lastMoveByPlayerId = callerId;
    _lastTurnCompletedLines =
        outcome.newlyCompletedLinesByPlayer[callerId] ?? const [];
    _statusMessage = null;

    if (!_matchState.publicState.isFinished) {
      if (isBotMode) {
        notifyListeners();
        _scheduleBotTurnIfNeeded();
        return outcome;
      } else {
        _awaitingTurnHandover = true;
      }
    }

    notifyListeners();
    return outcome;
  }

  void _scheduleBotTurnIfNeeded() {
    _cancelBotTimer();
    if (_disposed ||
        !isBotMode ||
        phase != BingoMatchPhase.playing ||
        publicState.currentTurnPlayerId != BingoEngine.defaultPlayer2Id) {
      return;
    }

    _isBotThinking = true;
    notifyListeners();

    _botTimer = Timer(botThinkDelay, () {
      _botTimer = null;
      if (_disposed ||
          phase != BingoMatchPhase.playing ||
          publicState.currentTurnPlayerId != BingoEngine.defaultPlayer2Id) {
        _isBotThinking = false;
        return;
      }

      final botView = _matchState.viewFor(BingoEngine.defaultPlayer2Id);
      final chosenNumber = _bot.chooseNumber(
        botView,
        botDifficulty,
        random: _random,
      );

      final outcome = _engine.callNumber(
        _matchState,
        playerId: BingoEngine.defaultPlayer2Id,
        number: chosenNumber,
      );

      _isBotThinking = false;
      if (outcome.isSuccess) {
        _matchState = outcome.state;
        _lastMovedNumber = chosenNumber;
        _lastMoveByPlayerId = BingoEngine.defaultPlayer2Id;
        _lastTurnCompletedLines =
            outcome.newlyCompletedLinesByPlayer[BingoEngine.defaultPlayer1Id] ??
                const [];
      }
      notifyListeners();
    });
  }

  /// Cancels any pending scheduled bot action (e.g. when leaving or restarting).
  void cancelPendingBotTurn() {
    _cancelBotTimer();
    if (_isBotThinking) {
      _isBotThinking = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  void _cancelBotTimer() {
    _botTimer?.cancel();
    _botTimer = null;
  }

  /// Locks the current board behind the privacy handover screen for the next player.
  void lockAndHandOverTurn() {
    if (isBotMode || phase != BingoMatchPhase.playing || !_awaitingTurnHandover) {
      return;
    }
    _awaitingTurnHandover = false;
    _viewingPlayPlayerId = publicState.currentTurnPlayerId;
    _isPlayHandoverVisible = true;
    _lastTurnCompletedLines = const [];
    notifyListeners();
  }

  /// Resets the match for a fresh rematch, alternating the starting player.
  ///
  /// In [BingoMatchMode.vsBot], when [instantFreshBoards] is true, fresh
  /// randomized boards are dealt immediately for both the player and the bot.
  void startRematch({bool instantFreshBoards = true}) {
    _cancelBotTimer();
    _isBotThinking = false;
    _matchState = _engine.resetForRematch(_matchState, alternateStarter: true);
    _activeSetupPlayerId = BingoEngine.defaultPlayer1Id;
    _viewingPlayPlayerId = isBotMode
        ? BingoEngine.defaultPlayer1Id
        : _matchState.publicState.startingPlayerId;
    _isSetupHandoverVisible = false;
    _isPlayHandoverVisible = false;
    _awaitingTurnHandover = false;
    _draftCells = List<int?>.filled(BingoBoard.cellCount, null);
    _lastMovedNumber = null;
    _lastMoveByPlayerId = null;
    _lastTurnCompletedLines = const [];
    _statusMessage = null;

    if (isBotMode && instantFreshBoards) {
      final p1Board = BingoBoard.generateRandom(random: _random);
      final p2Board = BingoBoard.generateRandom(random: _random);
      _matchState = _engine
          .submitPlayerBoard(
            _matchState,
            playerId: BingoEngine.defaultPlayer1Id,
            board: p1Board,
          )
          .state;
      _matchState = _engine
          .submitPlayerBoard(
            _matchState,
            playerId: BingoEngine.defaultPlayer2Id,
            board: p2Board,
          )
          .state;
      notifyListeners();
      _scheduleBotTurnIfNeeded();
      return;
    }

    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelBotTimer();
    super.dispose();
  }
}
