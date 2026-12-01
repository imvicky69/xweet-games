import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';

class BingoRulesModal extends StatelessWidget {
  const BingoRulesModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: GameColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const BingoRulesModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: GameColors.borderMuted,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: GameColors.signalLime,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.grid_on_rounded,
                          size: 20,
                          color: GameColors.carbon,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'How to Play BINGO',
                        style: GoogleFonts.outfit(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: GameColors.carbon,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: GameColors.carbon),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Classic school-style 5×5 tactical number Bingo. Arrange 1–25 secretly, call numbers in turns, and complete five lines before your opponent.',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: GameColors.carbon,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: GameColors.paper,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: GameColors.borderMuted),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildRuleItem(
                      '1. Secret 5×5 Setup',
                      'Tap empty cells to place numbers 1–25 in order, tap a placed number to remove it, or tap Shuffle to randomize.',
                    ),
                    const SizedBox(height: 10),
                    _buildRuleItem(
                      '2. Play vs Computer or 2P Local',
                      'Challenge the offline Easy, Medium, or Hard Bot solo, or duel a friend on the same device with privacy handover shields.',
                    ),
                    const SizedBox(height: 10),
                    _buildRuleItem(
                      '3. Unlock B-I-N-G-O Letters',
                      'Every completed row, column, or main diagonal (12 possible lines) unlocks one letter of B-I-N-G-O.',
                    ),
                    const SizedBox(height: 10),
                    _buildRuleItem(
                      '4. First to 5 Lines Wins',
                      'The first player to complete 5 lines wins! If both players reach 5 lines on the same call, the match is a Draw.',
                    ),
                    const SizedBox(height: 10),
                    _buildRuleItem(
                      '5. Pass & Play Privacy',
                      'A handover shield hides each board between turns so players never see each other’s layout.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('GOT IT, READY TO PLAY'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRuleItem(String title, String desc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: GameColors.carbon,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          desc,
          style: GoogleFonts.outfit(
            fontSize: 12,
            color: GameColors.terrain,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}
