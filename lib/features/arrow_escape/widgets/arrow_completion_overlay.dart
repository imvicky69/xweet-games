import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';

/// Smooth animated level completion card overlay.
class ArrowCompletionOverlay extends StatelessWidget {
  final int levelNumber;
  final int moves;
  final int totalArrows;
  final VoidCallback onNextLevel;
  final VoidCallback onReplay;

  const ArrowCompletionOverlay({
    super.key,
    required this.levelNumber,
    required this.moves,
    required this.totalArrows,
    required this.onNextLevel,
    required this.onReplay,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.90 + 0.10 * value,
            child: child,
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: GameColors.surfaceWhite,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: GameColors.carbon, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: GameColors.carbon.withValues(alpha: 0.14),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: GameColors.signalLime,
                shape: BoxShape.circle,
                border: Border.all(color: GameColors.carbon, width: 1.4),
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 30,
                color: GameColors.carbon,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Level $levelNumber Cleared',
              style: GoogleFonts.outfit(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: GameColors.carbon,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$totalArrows arrows escaped in $moves moves',
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: GameColors.terrain,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const ValueKey('arrow_next_level_button'),
                onPressed: onNextLevel,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text('LEVEL ${levelNumber + 1}'),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: onReplay,
              child: Text(
                'Replay Level',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: GameColors.terrain,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
