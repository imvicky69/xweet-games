import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';
import 'package:xweet_games/core/services/audio_service.dart';
import 'package:xweet_games/core/services/storage_service.dart';

import '../engine/bingo_engine_library.dart';
import '../logic/bingo_game_controller.dart';
import '../widgets/bingo_header_letters.dart';
import '../widgets/bingo_rules_modal.dart';
import 'bingo_match_screen.dart';

class BingoLobbyScreen extends StatefulWidget {
  const BingoLobbyScreen({super.key});

  @override
  State<BingoLobbyScreen> createState() => _BingoLobbyScreenState();
}

class _BingoLobbyScreenState extends State<BingoLobbyScreen> {
  late final TextEditingController _p1Controller;
  late final TextEditingController _p2Controller;
  late BingoBotDifficulty _selectedDifficulty;

  @override
  void initState() {
    super.initState();
    _p1Controller = TextEditingController(
      text: StorageService.instance.bingoLastP1Name,
    );
    _p2Controller = TextEditingController(
      text: StorageService.instance.bingoLastP2Name,
    );
    _selectedDifficulty = BingoBotDifficulty.fromName(
      StorageService.instance.bingoBotDifficulty,
    );
  }

  @override
  void dispose() {
    _p1Controller.dispose();
    _p2Controller.dispose();
    super.dispose();
  }

  Future<void> _selectDifficulty(BingoBotDifficulty difficulty) async {
    AudioService.instance.triggerSelectionHaptic();
    setState(() => _selectedDifficulty = difficulty);
    await StorageService.instance.setBingoBotDifficulty(difficulty.name);
  }

  Future<void> _startVsComputer() async {
    AudioService.instance.triggerHeavyHaptic();
    AudioService.instance.playTapSound();

    await Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => BingoMatchScreen(
              mode: BingoMatchMode.vsBot,
              botDifficulty: _selectedDifficulty,
              player1Name: 'You',
            ),
          ),
        )
        .then((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  Future<void> _startPassAndPlay() async {
    AudioService.instance.triggerHeavyHaptic();
    AudioService.instance.playTapSound();

    final p1Name = _p1Controller.text.trim().isEmpty
        ? 'Player 1'
        : _p1Controller.text.trim();
    final p2Name = _p2Controller.text.trim().isEmpty
        ? 'Player 2'
        : _p2Controller.text.trim();

    await StorageService.instance.setBingoPlayerNames(
      player1Name: p1Name,
      player2Name: p2Name,
    );

    if (!mounted) return;
    await Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => BingoMatchScreen(
              mode: BingoMatchMode.passAndPlay,
              player1Name: p1Name,
              player2Name: p2Name,
            ),
          ),
        )
        .then((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final diffName = _selectedDifficulty.name;
    final botPlayed = StorageService.instance.getBingoBotPlayed(diffName);
    final botWins = StorageService.instance.getBingoBotWins(diffName);
    final botLosses = StorageService.instance.getBingoBotLosses(diffName);
    final botDraws = StorageService.instance.getBingoBotDraws(diffName);

    final matches = StorageService.instance.bingoMatchesPlayed;
    final p1Wins = StorageService.instance.bingoP1Wins;
    final p2Wins = StorageService.instance.bingoP2Wins;
    final draws = StorageService.instance.bingoDraws;

    return Scaffold(
      backgroundColor: GameColors.paper,
      appBar: AppBar(
        title: Text(
          'BINGO',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: GameColors.carbon,
            letterSpacing: -0.2,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(50),
              onTap: () {
                AudioService.instance.triggerSelectionHaptic();
                BingoRulesModal.show(context);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: GameColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(color: GameColors.borderMuted, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.help_outline_rounded,
                      size: 16,
                      color: GameColors.carbon,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'How to Play',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: GameColors.carbon,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            // Hero Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: GameColors.surfaceWhite,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: GameColors.borderMuted),
                boxShadow: [
                  BoxShadow(
                    color: GameColors.carbon.withValues(alpha: 0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: GameColors.signalLime,
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(color: GameColors.carbon, width: 1),
                    ),
                    child: Text(
                      '5×5 NUMBER DUEL',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: GameColors.carbon,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Classic BINGO',
                    style: GoogleFonts.outfit(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: GameColors.carbon,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Secret 1–25 Grids • 12 Winning Lines • Offline Ready',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      color: GameColors.terrain,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: GameColors.paper,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: GameColors.borderMuted),
                    ),
                    child: const BingoHeaderLetters(unlockedCount: 5, compact: true),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Mode 1: Play vs Computer
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: GameColors.surfaceWhite,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: GameColors.carbon, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: GameColors.signalLime.withValues(alpha: 0.14),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: GameColors.signalLime,
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(color: GameColors.carbon, width: 1),
                        ),
                        child: Text(
                          'SINGLE PLAYER',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: GameColors.carbon,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      Text(
                        'OFFLINE BOT',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: GameColors.terrain,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Play vs Computer',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: GameColors.carbon,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _selectedDifficulty.description,
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: GameColors.terrain,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Difficulty Selector Pills
                  Row(
                    children: BingoBotDifficulty.values.map((diff) {
                      final isSelected = diff == _selectedDifficulty;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: diff == BingoBotDifficulty.hard ? 0 : 8,
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _selectDifficulty(diff),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? GameColors.carbon
                                    : GameColors.paper,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? GameColors.carbon
                                      : GameColors.borderMuted,
                                  width: 1.2,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  diff.label,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: isSelected
                                        ? GameColors.signalLime
                                        : GameColors.carbon,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 12),

                  // Per-Difficulty Stats Row
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      color: GameColors.paper,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: GameColors.borderMuted),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildCompactStat('$botPlayed', 'Played'),
                        _buildCompactStat('$botWins', 'Wins'),
                        _buildCompactStat('$botLosses', 'Losses'),
                        _buildCompactStat('$botDraws', 'Draws'),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _startVsComputer,
                      icon: const Icon(Icons.smart_toy_rounded, size: 20),
                      label: const Text('PLAY VS COMPUTER'),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Mode 2: Local Two Players (Pass & Play)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: GameColors.surfaceWhite,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: GameColors.borderMuted, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: GameColors.carbon.withValues(alpha: 0.04),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: GameColors.mist.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(color: GameColors.carbon, width: 1),
                        ),
                        child: Text(
                          'PASS & PLAY',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: GameColors.carbon,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      Text(
                        '2 PLAYERS',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: GameColors.terrain,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Local Two Players',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: GameColors.carbon,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Privacy handover shields keep each player’s 5×5 board hidden between turns.',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: GameColors.terrain,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2P Stats Summary
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      color: GameColors.paper,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: GameColors.borderMuted),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildCompactStat('$matches', 'Matches'),
                        _buildCompactStat('$p1Wins', 'P1 Wins'),
                        _buildCompactStat('$p2Wins', 'P2 Wins'),
                        _buildCompactStat('$draws', 'Draws'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildPlayerField(
                          label: 'Player 1',
                          controller: _p1Controller,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildPlayerField(
                          label: 'Player 2',
                          controller: _p2Controller,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _startPassAndPlay,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: GameColors.paper,
                        side: const BorderSide(color: GameColors.carbon, width: 1.4),
                      ),
                      icon: const Icon(Icons.group_rounded, size: 20),
                      label: const Text('PLAY TWO PLAYERS'),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Future-mode architecture placeholder (informational only)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF9F8F3),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: GameColors.borderMuted),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: GameColors.mist.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.hub_rounded,
                      size: 18,
                      color: GameColors.carbon,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Online Room Codes & Friends',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: GameColors.carbon,
                          ),
                        ),
                        Text(
                          'Coming soon in a future update — zero network needed today.',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: GameColors.terrain,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerField({
    required String label,
    required TextEditingController controller,
  }) {
    return TextField(
      controller: controller,
      maxLength: 16,
      style: GoogleFonts.outfit(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: GameColors.carbon,
      ),
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        isDense: true,
        filled: true,
        fillColor: GameColors.paper,
        labelStyle: GoogleFonts.outfit(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: GameColors.terrain,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: GameColors.borderMuted),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: GameColors.borderMuted),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: GameColors.carbon, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildCompactStat(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: GameColors.carbon,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: GameColors.terrain,
          ),
        ),
      ],
    );
  }
}
