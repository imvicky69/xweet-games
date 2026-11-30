import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';
import 'package:xweet_games/core/services/audio_service.dart';

import '../engine/bingo_engine_library.dart';
import 'bingo_board_grid.dart';
import 'bingo_header_letters.dart';

enum _ResultTab { overview, boards, moves }

/// Winner / Draw result dialog with post-match board reveal and play-by-play log.
class BingoResultModal extends StatefulWidget {
  final BingoPublicMatchState publicState;
  final Map<String, BingoPrivateBoardState>? revealedBoards;
  final VoidCallback onRematch;
  final VoidCallback onExit;

  const BingoResultModal({
    super.key,
    required this.publicState,
    this.revealedBoards,
    required this.onRematch,
    required this.onExit,
  });

  static Future<void> show({
    required BuildContext context,
    required BingoPublicMatchState publicState,
    Map<String, BingoPrivateBoardState>? revealedBoards,
    required VoidCallback onRematch,
    required VoidCallback onExit,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => BingoResultModal(
        publicState: publicState,
        revealedBoards: revealedBoards,
        onRematch: onRematch,
        onExit: onExit,
      ),
    );
  }

  @override
  State<BingoResultModal> createState() => _BingoResultModalState();
}

class _BingoResultModalState extends State<BingoResultModal> {
  _ResultTab _activeTab = _ResultTab.overview;
  late String _selectedBoardPlayerId;

  @override
  void initState() {
    super.initState();
    // Default to showing the opponent's board (p2 / Bot) first.
    _selectedBoardPlayerId = widget.publicState.playerOrder.last;
  }

  @override
  Widget build(BuildContext context) {
    final publicState = widget.publicState;
    final result = publicState.result;
    final isDraw = result?.isDraw ?? false;
    final winner =
        result?.winnerId != null ? publicState.players[result!.winnerId!] : null;

    final p1 = publicState.players[publicState.playerOrder.first]!;
    final p2 = publicState.players[publicState.playerOrder.last]!;
    final hasReviewData =
        (widget.revealedBoards != null && widget.revealedBoards!.isNotEmpty) ||
            publicState.callHistory.isNotEmpty;

    final maxDialogHeight = MediaQuery.of(context).size.height * 0.84;

    return Dialog(
      backgroundColor: GameColors.surfaceWhite,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: GameColors.carbon, width: 1.5),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 420, maxHeight: maxDialogHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Compact Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: isDraw ? GameColors.mist : GameColors.signalLime,
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: GameColors.carbon, width: 1),
                ),
                child: Text(
                  isDraw ? 'SIMULTANEOUS BINGO' : 'BINGO VICTORY',
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: GameColors.carbon,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                isDraw
                    ? 'Match Draw!'
                    : winner?.displayName == 'You'
                        ? 'You Win!'
                        : '${winner?.displayName ?? 'Player'} Wins!',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: GameColors.carbon,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isDraw
                    ? 'Both players completed 5 lines on #${result?.winningNumber ?? '-'}.'
                    : 'Completed 5 lines in ${result?.totalTurns ?? 0} calls (winning #${result?.winningNumber ?? '-'}).',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: GameColors.terrain,
                  fontWeight: FontWeight.w600,
                ),
              ),

              if (hasReviewData) ...[
                const SizedBox(height: 14),
                _buildTabSwitcher(),
              ],

              const SizedBox(height: 14),

              // Scrollable Tab Body
              Flexible(
                child: SingleChildScrollView(
                  child: switch (_activeTab) {
                    _ResultTab.overview => _buildOverviewTab(
                        p1: p1,
                        p2: p2,
                        isDraw: isDraw,
                        winnerId: winner?.playerId,
                      ),
                    _ResultTab.boards => _buildBoardsTab(p1, p2),
                    _ResultTab.moves => _buildMovesTab(),
                  },
                ),
              ),

              const SizedBox(height: 16),

              // Pinned Bottom Actions
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: widget.onRematch,
                  icon: const Icon(Icons.replay_rounded, size: 20),
                  label: const Text('REMATCH'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: widget.onExit,
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('BACK TO LOBBY'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: GameColors.paper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GameColors.borderMuted),
      ),
      child: Row(
        children: [
          _buildTabPill(_ResultTab.overview, 'Overview'),
          if (widget.revealedBoards != null && widget.revealedBoards!.isNotEmpty)
            _buildTabPill(_ResultTab.boards, 'Boards'),
          _buildTabPill(_ResultTab.moves, 'How Played'),
        ],
      ),
    );
  }

  Widget _buildTabPill(_ResultTab tab, String label) {
    final isSelected = _activeTab == tab;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          AudioService.instance.triggerSelectionHaptic();
          setState(() => _activeTab = tab);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? GameColors.carbon : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? GameColors.signalLime : GameColors.terrain,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewTab({
    required BingoPublicPlayerProgress p1,
    required BingoPublicPlayerProgress p2,
    required bool isDraw,
    required String? winnerId,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildPlayerScoreRow(p1, isWinner: !isDraw && winnerId == p1.playerId),
        const SizedBox(height: 10),
        _buildPlayerScoreRow(p2, isWinner: !isDraw && winnerId == p2.playerId),
      ],
    );
  }

  Widget _buildBoardsTab(
    BingoPublicPlayerProgress p1,
    BingoPublicPlayerProgress p2,
  ) {
    final boards = widget.revealedBoards;
    if (boards == null || boards.isEmpty) {
      return const SizedBox.shrink();
    }

    final selectedBoard = boards[_selectedBoardPlayerId] ?? boards.values.first;
    final selectedProgress =
        widget.publicState.players[selectedBoard.playerId] ?? p2;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Player board switcher (defaults to opponent)
        Row(
          children: [p2, p1].map((player) {
            final isSelected = player.playerId == selectedBoard.playerId;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: player == p2 ? 8 : 0),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    AudioService.instance.triggerSelectionHaptic();
                    setState(() => _selectedBoardPlayerId = player.playerId);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? GameColors.signalLime.withValues(alpha: 0.4)
                          : GameColors.paper,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color:
                            isSelected ? GameColors.carbon : GameColors.borderMuted,
                        width: isSelected ? 1.4 : 1.0,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          player.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: GameColors.carbon,
                          ),
                        ),
                        Text(
                          '${player.completedLineCount} LINES',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: GameColors.terrain,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),

        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 270),
          child: BingoBoardGrid(
            cells: selectedBoard.board.cells,
            calledNumbers: widget.publicState.calledNumbers.toSet(),
            completedLines: selectedBoard.completedLines,
            lastCalledNumber: widget.publicState.lastCalledNumber,
            interactive: false,
            onCellTap: (_) {},
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '${selectedProgress.displayName} completed ${selectedBoard.completedLines.length} of 12 lines',
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: GameColors.terrain,
          ),
        ),
      ],
    );
  }

  Widget _buildMovesTab() {
    final history = widget.publicState.callHistory;
    if (history.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'No moves recorded.',
          style: GoogleFonts.outfit(fontSize: 13, color: GameColors.terrain),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: history.map((record) {
        final caller = widget.publicState.players[record.playerId];
        final isP1 = record.playerId == widget.publicState.playerOrder.first;
        final unlockedBadges = <String>[];
        record.linesUnlockedByPlayer.forEach((pid, count) {
          if (count > 0) {
            final name = widget.publicState.players[pid]?.displayName ?? pid;
            unlockedBadges.add('$name +$count');
          }
        });

        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: GameColors.paper,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: unlockedBadges.isNotEmpty
                  ? GameColors.carbon
                  : GameColors.borderMuted,
              width: unlockedBadges.isNotEmpty ? 1.1 : 0.9,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  '#${record.turnNumber}',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: GameColors.terrain,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isP1
                      ? GameColors.signalLime.withValues(alpha: 0.55)
                      : GameColors.mist.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: GameColors.carbon, width: 0.8),
                ),
                child: Text(
                  caller?.displayName ?? record.playerId,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: GameColors.carbon,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: unlockedBadges.isEmpty
                    ? Text(
                        'called',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: GameColors.terrain,
                          fontWeight: FontWeight.w500,
                        ),
                      )
                    : Text(
                        unlockedBadges.join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: GameColors.carbon,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 30,
                height: 26,
                decoration: BoxDecoration(
                  color: GameColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: GameColors.carbon, width: 1),
                ),
                child: Center(
                  child: Text(
                    '${record.number}',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: GameColors.carbon,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPlayerScoreRow(
    BingoPublicPlayerProgress player, {
    required bool isWinner,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isWinner
            ? GameColors.signalLime.withValues(alpha: 0.25)
            : GameColors.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isWinner ? GameColors.carbon : GameColors.borderMuted,
          width: isWinner ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                player.displayName,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: GameColors.carbon,
                ),
              ),
              Text(
                '${player.completedLineCount} LINES',
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: GameColors.terrain,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          BingoHeaderLetters(
            unlockedCount: player.bingoLettersUnlocked,
            compact: true,
          ),
        ],
      ),
    );
  }
}
