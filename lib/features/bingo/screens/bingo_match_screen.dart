import 'package:flutter/material.dart';

import '../engine/bingo_engine_library.dart';
import '../logic/bingo_game_controller.dart';
import 'bingo_playground_screen.dart';
import 'bingo_setup_screen.dart';

/// Host screen that owns [BingoGameController] for an entire match + rematch
/// lifecycle, ensuring the controller is never disposed during setup/play transitions.
class BingoMatchScreen extends StatefulWidget {
  final BingoMatchMode mode;
  final BingoBotDifficulty botDifficulty;
  final String player1Name;
  final String player2Name;

  const BingoMatchScreen({
    super.key,
    required this.mode,
    this.botDifficulty = BingoBotDifficulty.medium,
    this.player1Name = 'Player 1',
    this.player2Name = 'Player 2',
  });

  @override
  State<BingoMatchScreen> createState() => _BingoMatchScreenState();
}

class _BingoMatchScreenState extends State<BingoMatchScreen> {
  late final BingoGameController _controller;

  @override
  void initState() {
    super.initState();
    _controller = BingoGameController(
      mode: widget.mode,
      botDifficulty: widget.botDifficulty,
      player1Name: widget.player1Name,
      player2Name: widget.player2Name,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.phase == BingoMatchPhase.setup) {
          return BingoSetupScreen(
            controller: _controller,
            managedByMatchHost: true,
          );
        }
        return BingoPlaygroundScreen(
          controller: _controller,
          managedByMatchHost: true,
        );
      },
    );
  }
}
