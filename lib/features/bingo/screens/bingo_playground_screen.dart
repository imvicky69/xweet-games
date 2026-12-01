import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';
import 'package:xweet_games/core/services/audio_service.dart';
import 'package:xweet_games/core/services/storage_service.dart';

import '../engine/bingo_engine_library.dart';
import '../logic/bingo_game_controller.dart';
import '../widgets/bingo_board_grid.dart';
import '../widgets/bingo_handover_overlay.dart';
import '../widgets/bingo_header_letters.dart';
import '../widgets/bingo_result_modal.dart';
import '../widgets/bingo_rules_modal.dart';
import 'bingo_setup_screen.dart';

class BingoPlaygroundScreen extends StatefulWidget {
  final BingoGameController? controller;
  final bool managedByMatchHost;

  const BingoPlaygroundScreen({
    super.key,
    this.controller,
    this.managedByMatchHost = false,
  });

  @override
  State<BingoPlaygroundScreen> createState() => _BingoPlaygroundScreenState();
}

class _BingoPlaygroundScreenState extends State<BingoPlaygroundScreen> {
  late final BingoGameController _controller;
  late final bool _ownsController;
  bool _resultHandled = false;
  int _lastHapticCallCount = 0;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? BingoGameController();
    _lastHapticCallCount = _controller.publicState.calledNumbers.length;
    _controller.addListener(_onControllerUpdate);
    _checkMatchFinished();
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerUpdate);
    _controller.cancelPendingBotTurn();
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _onControllerUpdate() {
    final callCount = _controller.publicState.calledNumbers.length;
    if (callCount > _lastHapticCallCount &&
        _controller.lastMoveByPlayerId == BingoEngine.defaultPlayer2Id &&
        _controller.isBotMode &&
        !_controller.isFinished) {
      if (_controller.lastTurnCompletedLines.isNotEmpty) {
        AudioService.instance.triggerHeavyHaptic();
      } else {
        AudioService.instance.triggerSelectionHaptic();
      }
    }
    _lastHapticCallCount = callCount;
    _checkMatchFinished();
  }

  void _checkMatchFinished() {
    if (!_controller.isFinished || _resultHandled) return;
    _resultHandled = true;

    AudioService.instance.triggerHeavyHaptic();
    AudioService.instance.playTapSound();

    final result = _controller.publicState.result!;
    if (_controller.isBotMode) {
      StorageService.instance.recordBingoBotMatch(
        difficultyName: _controller.botDifficulty.name,
        isDraw: result.isDraw,
        humanWon: result.winnerId == BingoEngine.defaultPlayer1Id,
      );
    } else {
      StorageService.instance.recordBingoMatch(
        isDraw: result.isDraw,
        winnerSlot: result.winnerId,
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      BingoResultModal.show(
        context: context,
        publicState: _controller.publicState,
        revealedBoards: _controller.postMatchBoards,
        onRematch: () {
          Navigator.of(context).pop();
          _resultHandled = false;
          _lastHapticCallCount = 0;
          if (_controller.isBotMode) {
            _controller.startRematch(instantFreshBoards: true);
          } else {
            _controller.startRematch(instantFreshBoards: false);
            if (!widget.managedByMatchHost) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => BingoSetupScreen(controller: _controller),
                ),
              );
            }
          }
        },
        onExit: () {
          Navigator.of(context).pop();
          Navigator.of(context).pop();
        },
      );
    });
  }

  Future<bool> _confirmExit() async {
    if (_controller.isFinished) return true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: GameColors.surfaceWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: GameColors.carbon, width: 1.2),
        ),
        title: Row(
          children: [
            const Icon(Icons.flag_rounded, color: GameColors.carbon, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Exit Match?',
                style: GoogleFonts.outfit(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: GameColors.carbon,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          _controller.isBotMode
              ? 'Leaving now will end the current match against the Computer.'
              : 'Leaving now will end the current pass-and-play BINGO match.',
          style: GoogleFonts.outfit(
            fontSize: 13,
            color: GameColors.terrain,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Continue Match',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w700,
                color: GameColors.terrain,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Exit Match'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _onCellTap(int cellIndex) {
    if (!_controller.isHumanTurnInPlay) return;
    final view = _controller.activePlayerView;
    final board = view.myBoard?.board;
    if (board == null) return;

    final number = board.cells[cellIndex];
    final outcome = _controller.callNumber(number);
    if (outcome == null || !outcome.isSuccess) return;

    final gainedLines = _controller.lastTurnCompletedLines;
    if (gainedLines.isNotEmpty || _controller.isFinished) {
      AudioService.instance.triggerHeavyHaptic();
    } else {
      AudioService.instance.triggerHaptic();
    }
    AudioService.instance.playTapSound();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirmExit();
        if (leave && context.mounted) {
          _controller.cancelPendingBotTurn();
          Navigator.of(context).pop();
        }
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final publicState = _controller.publicState;
          final view = _controller.activePlayerView;
          final me = view.me;
          final opponent = view.opponent;
          final myBoard = view.myBoard;
          final calledSet = publicState.calledNumbers.toSet();
          final isBotThinking = _controller.isBotThinking;

          return Scaffold(
            backgroundColor: GameColors.paper,
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: GameColors.carbon),
                onPressed: () async {
                  AudioService.instance.triggerSelectionHaptic();
                  final leave = await _confirmExit();
                  if (leave && context.mounted) {
                    _controller.cancelPendingBotTurn();
                    Navigator.of(context).pop();
                  }
                },
              ),
              title: Text(
                'BINGO',
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: GameColors.carbon,
                ),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: GameColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(color: GameColors.borderMuted),
                      ),
                      child: Text(
                        '${publicState.calledNumbers.length}/25',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: GameColors.carbon,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'How to Play',
                  icon: const Icon(Icons.help_outline_rounded, color: GameColors.carbon),
                  onPressed: () {
                    AudioService.instance.triggerSelectionHaptic();
                    BingoRulesModal.show(context);
                  },
                ),
              ],
            ),
            body: SafeArea(
              child: _controller.isPlayHandoverVisible
                  ? BingoHandoverOverlay(
                      badgeText: 'TURN PRIVACY SHIELD',
                      playerName: _controller.activePlayPlayer.displayName,
                      subtitle:
                          'Make sure ${_controller.opponentPlayPlayer?.displayName ?? 'your opponent'} is not looking at the screen before revealing your board.',
                      lastCalledNumber: publicState.lastCalledNumber,
                      buttonLabel: 'REVEAL MY BOARD',
                      onReveal: () {
                        AudioService.instance.triggerSelectionHaptic();
                        _controller.revealPlayBoard();
                      },
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final heightBound =
                            (constraints.maxHeight - 260).clamp(200.0, 380.0);
                        final widthBound =
                            (constraints.maxWidth - 32).clamp(200.0, 380.0);
                        final maxGridWidth =
                            widthBound < heightBound ? widthBound : heightBound;

                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Turn & Opponent Progress Header Card
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: GameColors.surfaceWhite,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: GameColors.borderMuted),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          alignment: WrapAlignment.spaceBetween,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            AnimatedContainer(
                                              duration: const Duration(milliseconds: 200),
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isBotThinking
                                                    ? GameColors.mist
                                                    : GameColors.signalLime,
                                                borderRadius:
                                                    BorderRadius.circular(50),
                                                border: Border.all(
                                                  color: GameColors.carbon,
                                                  width: 1,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (isBotThinking) ...[
                                                    const SizedBox(
                                                      width: 10,
                                                      height: 10,
                                                      child: CircularProgressIndicator(
                                                        strokeWidth: 1.8,
                                                        color: GameColors.carbon,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                  ],
                                                  Text(
                                                    _buildTurnBadgeText(me),
                                                    style: GoogleFonts.outfit(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w900,
                                                      color: GameColors.carbon,
                                                      letterSpacing: 0.4,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (opponent != null)
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: GameColors.paper,
                                                  borderRadius:
                                                      BorderRadius.circular(50),
                                                  border: Border.all(
                                                    color: GameColors.borderMuted,
                                                  ),
                                                ),
                                                child: Text(
                                                  '${opponent.displayName}: ${opponent.bingoLettersUnlocked}/5',
                                                  style: GoogleFonts.outfit(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: GameColors.carbon,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        BingoHeaderLetters(
                                          unlockedCount: me?.bingoLettersUnlocked ?? 0,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          _buildStatusHintText(),
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.outfit(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: GameColors.terrain,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  // Interactive 5x5 Gameplay Grid
                                  if (myBoard != null)
                                    Center(
                                      child: SizedBox(
                                        width: maxGridWidth,
                                        child: BingoBoardGrid(
                                          cells: myBoard.board.cells,
                                          calledNumbers: calledSet,
                                          completedLines: myBoard.completedLines,
                                          lastCalledNumber:
                                              publicState.lastCalledNumber,
                                          interactive: _controller.isHumanTurnInPlay,
                                          onCellTap: _onCellTap,
                                        ),
                                      ),
                                    ),

                                  if (_controller.awaitingTurnHandover &&
                                      !_controller.isBotMode) ...[
                                    const SizedBox(height: 14),
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        AudioService.instance.triggerSelectionHaptic();
                                        _controller.lockAndHandOverTurn();
                                      },
                                      icon: const Icon(Icons.visibility_off_rounded,
                                          size: 20),
                                      label: Text(
                                        'HIDE BOARD & PASS TO ${_controller.nextTurnPlayer.displayName.toUpperCase()}',
                                      ),
                                    ),
                                  ],

                                  const SizedBox(height: 14),

                                  // Called Numbers History
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: GameColors.surfaceWhite,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(color: GameColors.borderMuted),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'CALLED NUMBERS',
                                          style: GoogleFonts.outfit(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: GameColors.terrain,
                                            letterSpacing: 0.6,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        if (publicState.calledNumbers.isEmpty)
                                          Text(
                                            'No numbers called yet.',
                                            style: GoogleFonts.outfit(
                                              fontSize: 12,
                                              color: GameColors.terrain,
                                            ),
                                          )
                                        else
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: publicState
                                                .calledNumbers.reversed
                                                .map((n) {
                                              final isLatest =
                                                  n == publicState.lastCalledNumber;
                                              return Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isLatest
                                                      ? GameColors.signalLime
                                                      : GameColors.paper,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: isLatest
                                                        ? GameColors.carbon
                                                        : GameColors.borderMuted,
                                                  ),
                                                ),
                                                child: Text(
                                                  '$n',
                                                  style: GoogleFonts.outfit(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w800,
                                                    color: GameColors.carbon,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          );
        },
      ),
    );
  }

  String _buildTurnBadgeText(BingoPublicPlayerProgress? me) {
    if (_controller.isBotMode) {
      if (_controller.isBotThinking) return 'COMPUTER TURN';
      if (_controller.isFinished) return 'MATCH COMPLETE';
      return 'YOUR TURN';
    }
    if (_controller.awaitingTurnHandover) return 'TURN COMPLETE';
    return '${me?.displayName.toUpperCase() ?? 'PLAYER'}\'S TURN';
  }

  String _buildStatusHintText() {
    final number = _controller.lastMovedNumber;
    final gained = _controller.lastTurnCompletedLines;
    if (_controller.isBotMode) {
      if (_controller.isBotThinking) {
        return 'Bot (${_controller.botDifficulty.label}) is thinking...';
      }
      if (_controller.lastMoveByPlayerId == BingoEngine.defaultPlayer2Id &&
          number != null) {
        if (gained.isNotEmpty) {
          return 'Bot called #$number — You unlocked ${gained.length} line${gained.length > 1 ? 's' : ''}! Your turn.';
        }
        return 'Bot called #$number — Tap your next number';
      }
      return 'Tap any uncalled number on your 5×5 grid';
    }

    if (_controller.awaitingTurnHandover) {
      if (gained.isNotEmpty) {
        return 'Called #$number — Unlocked ${gained.length} new line${gained.length > 1 ? 's' : ''}!';
      }
      return 'Called #$number — Lock your board before passing the device.';
    }
    return 'Tap any uncalled number on your 5×5 grid';
  }
}
