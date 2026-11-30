import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';
import 'package:xweet_games/core/services/audio_service.dart';

import '../engine/bingo_engine_library.dart';
import '../logic/bingo_game_controller.dart';
import '../widgets/bingo_board_grid.dart';
import '../widgets/bingo_handover_overlay.dart';
import '../widgets/bingo_rules_modal.dart';
import 'bingo_playground_screen.dart';

class BingoSetupScreen extends StatefulWidget {
  final BingoGameController? controller;
  final bool managedByMatchHost;

  const BingoSetupScreen({
    super.key,
    this.controller,
    this.managedByMatchHost = false,
  });

  @override
  State<BingoSetupScreen> createState() => _BingoSetupScreenState();
}

class _BingoSetupScreenState extends State<BingoSetupScreen> {
  late final BingoGameController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? BingoGameController();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<bool> _confirmExit() async {
    final hasProgress = _controller.canClearDraft ||
        _controller.activeSetupPlayerId != BingoEngine.defaultPlayer1Id;
    if (!hasProgress) return true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: GameColors.surfaceWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: GameColors.carbon, width: 1.2),
        ),
        title: Text(
          'Leave Board Setup?',
          style: GoogleFonts.outfit(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: GameColors.carbon,
          ),
        ),
        content: Text(
          'Your current board arrangement for this match will be discarded.',
          style: GoogleFonts.outfit(
            fontSize: 13,
            color: GameColors.terrain,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Stay',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w700,
                color: GameColors.terrain,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _onReadyPressed() {
    AudioService.instance.triggerHeavyHaptic();
    AudioService.instance.playTapSound();

    final submitted = _controller.confirmSetupBoard();
    if (!submitted) return;

    if (!widget.managedByMatchHost &&
        _controller.phase == BingoMatchPhase.playing &&
        mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => BingoPlaygroundScreen(controller: _controller),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirmExit();
        if (leave && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final player = _controller.activeSetupPlayer;
          final validation = _controller.draftValidation;
          final nextNum = validation.nextAvailableNumber;
          final isFinalSetupStep = _controller.isBotMode ||
              _controller.activeSetupPlayerId != BingoEngine.defaultPlayer1Id;

          return Scaffold(
            backgroundColor: GameColors.paper,
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: GameColors.carbon),
                onPressed: () async {
                  AudioService.instance.triggerSelectionHaptic();
                  final leave = await _confirmExit();
                  if (leave && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
              title: Text(
                'Board Setup',
                style: GoogleFonts.outfit(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: GameColors.carbon,
                ),
              ),
              actions: [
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
              child: _controller.isSetupHandoverVisible
                  ? BingoHandoverOverlay(
                      badgeText: 'SECRET SETUP HANDOVER',
                      playerName: player.displayName,
                      subtitle:
                          'Player 1 has locked their board. Pass the device to ${player.displayName} so they can arrange numbers 1–25 privately.',
                      buttonLabel: 'ARRANGE MY BOARD',
                      onReveal: () {
                        AudioService.instance.triggerSelectionHaptic();
                        _controller.revealSetupAfterHandover();
                      },
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final heightBound =
                            (constraints.maxHeight - 230).clamp(210.0, 380.0);
                        final widthBound =
                            (constraints.maxWidth - 32).clamp(210.0, 380.0);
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
                                  // Active Player, Subtle Prompt & Arrangement Progress
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: GameColors.surfaceWhite,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: GameColors.borderMuted),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: GameColors.signalLime,
                                            borderRadius: BorderRadius.circular(50),
                                            border: Border.all(
                                              color: GameColors.carbon,
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            _controller.isBotMode
                                                ? 'VS ${_controller.botDifficulty.label.toUpperCase()} BOT'
                                                : player.displayName.toUpperCase(),
                                            style: GoogleFonts.outfit(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                              color: GameColors.carbon,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            nextNum != null
                                                ? 'Tap a cell to place $nextNum'
                                                : 'All 25 placed • Tap any cell to remove',
                                            style: GoogleFonts.outfit(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: GameColors.carbon,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${validation.placedCount}/25',
                                          style: GoogleFonts.outfit(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                            color: validation.isValid
                                                ? GameColors.carbon
                                                : GameColors.terrain,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),

                                  // 5x5 Setup Grid
                                  Center(
                                    child: SizedBox(
                                      width: maxGridWidth,
                                      child: BingoBoardGrid(
                                        cells: _controller.draftCells,
                                        onCellTap: (index) {
                                          AudioService.instance.triggerSelectionHaptic();
                                          AudioService.instance.playTapSound();
                                          _controller.tapSetupCell(index);
                                        },
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  // Setup Actions: Shuffle & Clear
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 12),
                                          ),
                                          onPressed: () {
                                            AudioService.instance.triggerHaptic();
                                            _controller.shuffleDraft();
                                          },
                                          icon: const Icon(Icons.shuffle_rounded, size: 18),
                                          label: const Text('Shuffle'),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 12),
                                          ),
                                          onPressed: _controller.canClearDraft
                                              ? () {
                                                  AudioService.instance
                                                      .triggerSelectionHaptic();
                                                  _controller.clearDraft();
                                                }
                                              : null,
                                          icon: const Icon(Icons.delete_sweep_rounded,
                                              size: 18),
                                          label: const Text('Clear'),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // Ready CTA
                                  ElevatedButton.icon(
                                    onPressed: _controller.isDraftReady
                                        ? _onReadyPressed
                                        : null,
                                    icon: const Icon(Icons.check_circle_rounded, size: 20),
                                    label: Text(
                                      isFinalSetupStep
                                          ? 'READY — START MATCH'
                                          : 'READY — LOCK BOARD',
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
}
