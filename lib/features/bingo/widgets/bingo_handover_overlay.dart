import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';

/// Full-screen opaque privacy shield shown between player turns and setup.
class BingoHandoverOverlay extends StatelessWidget {
  final String badgeText;
  final String playerName;
  final String subtitle;
  final String buttonLabel;
  final int? lastCalledNumber;
  final VoidCallback onReveal;

  const BingoHandoverOverlay({
    super.key,
    required this.badgeText,
    required this.playerName,
    required this.subtitle,
    required this.buttonLabel,
    required this.onReveal,
    this.lastCalledNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: GameColors.surfaceWhite,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: GameColors.carbon, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: GameColors.carbon.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: GameColors.mist.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: GameColors.carbon, width: 1),
                ),
                child: Text(
                  badgeText,
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: GameColors.carbon,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: GameColors.paper,
                  shape: BoxShape.circle,
                  border: Border.all(color: GameColors.carbon, width: 1.4),
                ),
                child: const Icon(
                  Icons.visibility_off_rounded,
                  size: 30,
                  color: GameColors.carbon,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Pass Device to $playerName',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: GameColors.carbon,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: GameColors.terrain,
                  height: 1.4,
                ),
              ),
              if (lastCalledNumber != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: GameColors.paper,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: GameColors.borderMuted),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'LAST CALLED NUMBER:',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: GameColors.terrain,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: GameColors.signalLime,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: GameColors.carbon, width: 1),
                        ),
                        child: Text(
                          '$lastCalledNumber',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: GameColors.carbon,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onReveal,
                  icon: const Icon(Icons.visibility_rounded, size: 20),
                  label: Text(buttonLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
