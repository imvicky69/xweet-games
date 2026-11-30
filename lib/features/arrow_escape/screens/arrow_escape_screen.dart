import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';
import 'package:xweet_games/core/services/audio_service.dart';

import '../logic/arrow_escape_controller.dart';
import '../models/arrow_escape_state.dart';
import '../widgets/arrow_board_widget.dart';
import '../widgets/arrow_completion_overlay.dart';
import '../widgets/arrow_out_of_lives_overlay.dart';
import '../widgets/arrow_top_bar.dart';

/// Main playable screen for Arrow Escape.
class ArrowEscapeScreen extends StatefulWidget {
  final ArrowEscapeController? controller;
  final int? initialLevelNumber;

  const ArrowEscapeScreen({
    super.key,
    this.controller,
    this.initialLevelNumber,
  });

  @override
  State<ArrowEscapeScreen> createState() => _ArrowEscapeScreenState();
}

class _ArrowEscapeScreenState extends State<ArrowEscapeScreen> {
  late final ArrowEscapeController _controller;
  late final bool _ownsController;
  bool _showCompletionOverlay = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? ArrowEscapeController();
    if (_controller.state == null) {
      _controller.init(initialLevelNumber: widget.initialLevelNumber);
    }
    _controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _onControllerChanged() {
    final state = _controller.state;
    if (state == null) return;

    if (!state.isCompleted && _showCompletionOverlay) {
      setState(() {
        _showCompletionOverlay = false;
      });
    }
  }

  void _handleBoardCleared() {
    if (!mounted) return;
    if (_controller.state?.isCompleted == true && !_showCompletionOverlay) {
      AudioService.instance.triggerHeavyHaptic();
      setState(() {
        _showCompletionOverlay = true;
      });
    }
  }

  void _onRestart() {
    AudioService.instance.triggerSelectionHaptic();
    setState(() {
      _showCompletionOverlay = false;
    });
    _controller.restartLevel();
  }

  void _onHint() {
    AudioService.instance.triggerSelectionHaptic();
    _controller.requestHint();
  }

  void _onNextLevel() {
    AudioService.instance.triggerHeavyHaptic();
    AudioService.instance.playTapSound();
    setState(() {
      _showCompletionOverlay = false;
    });
    _controller.nextLevel();
  }

  Future<void> _showLevelSelector() async {
    final state = _controller.state;
    if (state == null) return;
    AudioService.instance.triggerSelectionHaptic();

    final highest = _controller.highestUnlockedLevel;
    final current = state.level.levelNumber;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: GameColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: GameColors.carbon, width: 1.2),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: GameColors.borderMuted,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Select Level',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: GameColors.carbon,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Unlocked up to Level $highest • Unlimited offline levels',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: GameColors.terrain,
                  ),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: GridView.builder(
                    shrinkWrap: true,
                    itemCount: highest,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 1.15,
                    ),
                    itemBuilder: (_, index) {
                      final lvl = index + 1;
                      final isSelected = lvl == current;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          AudioService.instance.triggerSelectionHaptic();
                          setState(() {
                            _showCompletionOverlay = false;
                          });
                          _controller.loadLevel(lvl);
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSelected
                                ? GameColors.signalLime
                                : GameColors.paper,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? GameColors.carbon
                                  : GameColors.borderMuted,
                              width: isSelected ? 1.4 : 1.0,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '$lvl',
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: GameColors.carbon,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final state = _controller.state;
        if (state == null) {
          return const Scaffold(
            backgroundColor: GameColors.paper,
            body: Center(
              child: CircularProgressIndicator(color: GameColors.carbon),
            ),
          );
        }

        final level = state.level;
        final cleared = state.clearedArrowIds.length;
        final total = state.totalCount;
        final progress = total == 0 ? 0.0 : cleared / total;

        return Scaffold(
          backgroundColor: GameColors.paper,
          body: SafeArea(
            child: Column(
              children: [
                ArrowTopBar(
                  levelNumber: level.levelNumber,
                  lives: state.lives,
                  maxLives: ArrowEscapeState.maxLives,
                  hasHintActive: state.hintedArrowId != null,
                  canRestart: !state.isCompleted,
                  canHint: !state.isCompleted && !state.isFailed,
                  onBack: () {
                    AudioService.instance.triggerSelectionHaptic();
                    Navigator.of(context).pop();
                  },
                  onLevelTap: _showLevelSelector,
                  onRestart: _onRestart,
                  onHint: _onHint,
                ),

                // Subtle Minimal Progress Bar & Counter
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                            backgroundColor:
                                GameColors.terrain.withValues(alpha: 0.16),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              GameColors.carbon,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${state.remainingCount} left',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: GameColors.terrain,
                        ),
                      ),
                    ],
                  ),
                ),

                // Responsive Center Board + Completion Overlay
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        ArrowBoardWidget(
                          controller: _controller,
                          onBoardCleared: _handleBoardCleared,
                        ),
                        if (_showCompletionOverlay)
                          ArrowCompletionOverlay(
                            levelNumber: level.levelNumber,
                            moves: state.moves,
                            totalArrows: total,
                            onNextLevel: _onNextLevel,
                            onReplay: _onRestart,
                          ),
                        if (state.isFailed && !_showCompletionOverlay)
                          ArrowOutOfLivesOverlay(
                            levelNumber: level.levelNumber,
                            onRestart: _onRestart,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
