import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';

/// Minimal animated overlay shown when all 4 lives are spent on a level.
class ArrowOutOfLivesOverlay extends StatelessWidget {
  final int levelNumber;
  final VoidCallback onRestart;

  const ArrowOutOfLivesOverlay({
    super.key,
    required this.levelNumber,
    required this.onRestart,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 300),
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
                color: GameColors.error.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: GameColors.error, width: 1.4),
              ),
              child: const Icon(
                Icons.heart_broken_rounded,
                size: 28,
                color: GameColors.error,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Out of Lives',
              style: GoogleFonts.outfit(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: GameColors.carbon,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'You hit 4 blocked arrows on Level $levelNumber.',
              textAlign: TextAlign.center,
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
                key: const ValueKey('arrow_out_of_lives_restart_button'),
                onPressed: onRestart,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('RESTART LEVEL'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
