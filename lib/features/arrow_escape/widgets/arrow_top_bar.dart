import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';

/// Minimal editorial top bar with back navigation, level badge, heart lives,
/// restart, and hint controls.
class ArrowTopBar extends StatelessWidget {
  final int levelNumber;
  final int lives;
  final int maxLives;
  final bool hasHintActive;
  final bool canRestart;
  final bool canHint;
  final VoidCallback onBack;
  final VoidCallback onLevelTap;
  final VoidCallback onRestart;
  final VoidCallback onHint;

  const ArrowTopBar({
    super.key,
    required this.levelNumber,
    required this.lives,
    this.maxLives = 4,
    required this.hasHintActive,
    required this.canRestart,
    required this.canHint,
    required this.onBack,
    required this.onLevelTap,
    required this.onRestart,
    required this.onHint,
  });

  @override
  Widget build(BuildContext context) {
    final levelText = 'LVL ${levelNumber.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          _CircleControlButton(
            key: const ValueKey('arrow_back_button'),
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onTap: onBack,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    key: const ValueKey('arrow_level_badge'),
                    borderRadius: BorderRadius.circular(50),
                    onTap: onLevelTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: GameColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(50),
                        border: Border.all(color: GameColors.carbon, width: 1.2),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            levelText,
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: GameColors.carbon,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.expand_more_rounded,
                            size: 16,
                            color: GameColors.terrain,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    key: const ValueKey('arrow_lives_pill'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: GameColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(
                        color: lives <= 1
                            ? GameColors.error.withValues(alpha: 0.6)
                            : GameColors.borderMuted,
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(maxLives, (index) {
                        final isAlive = index < lives;
                        return Padding(
                          padding: EdgeInsets.only(
                            right: index == maxLives - 1 ? 0 : 3,
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, anim) => ScaleTransition(
                              scale: anim,
                              child: child,
                            ),
                            child: Icon(
                              isAlive
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              key: ValueKey('arrow_heart_${index}_$isAlive'),
                              size: 15,
                              color: isAlive
                                  ? GameColors.error
                                  : GameColors.terrain.withValues(alpha: 0.45),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _CircleControlButton(
            key: const ValueKey('arrow_restart_button'),
            icon: Icons.refresh_rounded,
            tooltip: 'Restart Level',
            onTap: canRestart ? onRestart : null,
          ),
          const SizedBox(width: 8),
          _CircleControlButton(
            key: const ValueKey('arrow_hint_button'),
            icon: Icons.lightbulb_outline_rounded,
            tooltip: 'Hint',
            backgroundColor:
                hasHintActive ? GameColors.signalLime : GameColors.surfaceWhite,
            borderColor:
                hasHintActive ? GameColors.carbon : GameColors.borderMuted,
            onTap: canHint ? onHint : null,
          ),
        ],
      ),
    );
  }
}

class _CircleControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color backgroundColor;
  final Color? borderColor;

  const _CircleControlButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.backgroundColor = GameColors.surfaceWhite,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        shape: CircleBorder(
          side: BorderSide(
            color: borderColor ?? GameColors.borderMuted,
            width: 1.2,
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              size: 19,
              color: enabled
                  ? GameColors.carbon
                  : GameColors.terrain.withValues(alpha: 0.45),
            ),
          ),
        ),
      ),
    );
  }
}
