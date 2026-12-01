import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';

/// Animated B-I-N-G-O letter row highlighting unlocked lines (0..5).
class BingoHeaderLetters extends StatelessWidget {
  static const List<String> _letters = ['B', 'I', 'N', 'G', 'O'];

  final int unlockedCount;
  final bool compact;

  const BingoHeaderLetters({
    super.key,
    required this.unlockedCount,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final size = compact ? 34.0 : 44.0;
    final fontSize = compact ? 16.0 : 20.0;

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(_letters.length, (index) {
        final isUnlocked = index < unlockedCount;
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 3 : 4),
          child: AnimatedScale(
            scale: isUnlocked ? 1.0 : 0.94,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: isUnlocked ? GameColors.signalLime : GameColors.surfaceWhite,
                borderRadius: BorderRadius.circular(compact ? 10 : 12),
                border: Border.all(
                  color: isUnlocked ? GameColors.carbon : GameColors.borderMuted,
                  width: isUnlocked ? 1.6 : 1.0,
                ),
                boxShadow: isUnlocked
                    ? [
                        BoxShadow(
                          color: GameColors.carbon.withValues(alpha: 0.12),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Text(
                  _letters[index],
                  style: GoogleFonts.outfit(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w900,
                    color: isUnlocked
                        ? GameColors.carbon
                        : GameColors.terrain.withValues(alpha: 0.65),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
      ),
    );
  }
}
