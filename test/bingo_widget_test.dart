import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xweet_games/core/services/storage_service.dart';
import 'package:xweet_games/core/theme/game_theme.dart';
import 'package:xweet_games/features/bingo/engine/bingo_engine_library.dart';
import 'package:xweet_games/features/bingo/logic/bingo_game_controller.dart';
import 'package:xweet_games/features/bingo/screens/bingo_lobby_screen.dart';
import 'package:xweet_games/features/bingo/screens/bingo_playground_screen.dart';
import 'package:xweet_games/features/bingo/screens/bingo_setup_screen.dart';
import 'package:xweet_games/features/bingo/widgets/bingo_board_grid.dart';
import 'package:xweet_games/features/bingo/widgets/bingo_handover_overlay.dart';
import 'package:xweet_games/features/bingo/widgets/bingo_result_modal.dart';
import 'package:xweet_games/features/bingo/widgets/bingo_rules_modal.dart';
import 'package:xweet_games/features/hub/screens/game_hub_screen.dart';
import 'package:xweet_games/features/word_ladder/logic/ladder_dictionary.dart';
import 'package:xweet_games/features/wordle/logic/word_repository.dart';
import 'package:xweet_games/main.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.init();
    await WordRepository.instance.init();
    await LadderDictionary.instance.init();
  });

  BingoGameController createReady2PController({
    required BingoBoard p1Board,
    required BingoBoard p2Board,
  }) {
    final controller = BingoGameController(mode: BingoMatchMode.passAndPlay);
    for (int n = 1; n <= 25; n++) {
      controller.tapSetupCell(p1Board.indexOfNumber(n));
    }
    controller.confirmSetupBoard();
    controller.revealSetupAfterHandover();
    for (int n = 1; n <= 25; n++) {
      controller.tapSetupCell(p2Board.indexOfNumber(n));
    }
    controller.confirmSetupBoard();
    return controller;
  }

  BingoGameController createReadyBotController({
    BingoBotDifficulty difficulty = BingoBotDifficulty.easy,
    Duration botThinkDelay = const Duration(milliseconds: 50),
    Random? random,
  }) {
    final controller = BingoGameController(
      mode: BingoMatchMode.vsBot,
      botDifficulty: difficulty,
      botThinkDelay: botThinkDelay,
      random: random ?? Random(123),
      player1Name: 'You',
    );
    controller.shuffleDraft();
    controller.confirmSetupBoard();
    return controller;
  }

  testWidgets('Hub navigation to BingoLobbyScreen shows Play vs Computer, Local Two Players, and How to Play',
      (WidgetTester tester) async {
    await tester.pumpWidget(const XweetGamesApp());
    await tester.pumpAndSettle();

    expect(find.byType(GameHubScreen), findsOneWidget);
    expect(find.text('5 GAMES'), findsOneWidget);

    final playBingoBtn = find.text('PLAY BINGO');
    await tester.scrollUntilVisible(playBingoBtn, 250);
    await tester.pumpAndSettle();

    await tester.tap(playBingoBtn);
    await tester.pumpAndSettle();

    expect(find.byType(BingoLobbyScreen), findsOneWidget);
    expect(find.text('Play vs Computer'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);

    // Switch difficulty to Hard and persist
    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();
    expect(StorageService.instance.bingoBotDifficulty, 'hard');

    await tester.scrollUntilVisible(find.text('Local Two Players'), 200);
    await tester.pumpAndSettle();
    expect(find.text('Local Two Players'), findsOneWidget);

    // Open How to Play modal
    await tester.tap(find.text('How to Play'));
    await tester.pumpAndSettle();

    expect(find.byType(BingoRulesModal), findsOneWidget);
    expect(find.text('How to Play BINGO'), findsOneWidget);

    final gotItBtn = find.text('GOT IT, READY TO PLAY');
    await tester.scrollUntilVisible(
      gotItBtn,
      200,
      scrollable: find.descendant(
        of: find.byType(BingoRulesModal),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(gotItBtn);
    await tester.pumpAndSettle();
    expect(find.byType(BingoRulesModal), findsNothing);
  });

  testWidgets('Refined manual board setup: sequential place, tap occupied to remove & reuse smallest, Shuffle, Clear, Ready',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: const BingoSetupScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0/25'), findsOneWidget);
    expect(find.text('Tap a cell to place 1'), findsOneWidget);

    final readyBtnBefore = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'READY — LOCK BOARD'),
    );
    expect(readyBtnBefore.onPressed, isNull);

    // Tap empty cells -> places 1, 2, 3
    await tester.tap(find.byKey(const ValueKey('bingo_cell_0')));
    await tester.pumpAndSettle();
    expect(find.text('1/25'), findsOneWidget);
    expect(find.text('Tap a cell to place 2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bingo_cell_1')));
    await tester.pumpAndSettle();
    expect(find.text('2/25'), findsOneWidget);
    expect(find.text('Tap a cell to place 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bingo_cell_2')));
    await tester.pumpAndSettle();
    expect(find.text('3/25'), findsOneWidget);
    expect(find.text('Tap a cell to place 4'), findsOneWidget);

    // Tap occupied cell 1 (has 2) -> removes 2, next prompt is 2
    await tester.tap(find.byKey(const ValueKey('bingo_cell_1')));
    await tester.pumpAndSettle();
    expect(find.text('2/25'), findsOneWidget);
    expect(find.text('Tap a cell to place 2'), findsOneWidget);

    // Tap empty cell 5 -> places 2, next prompt is 4
    await tester.tap(find.byKey(const ValueKey('bingo_cell_5')));
    await tester.pumpAndSettle();
    expect(find.text('3/25'), findsOneWidget);
    expect(find.text('Tap a cell to place 4'), findsOneWidget);

    // Clear resets to 0/25
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('0/25'), findsOneWidget);
    expect(find.text('Tap a cell to place 1'), findsOneWidget);

    // Shuffle fills 25/25 and enables Ready
    await tester.tap(find.text('Shuffle'));
    await tester.pumpAndSettle();
    expect(find.text('25/25'), findsOneWidget);
    expect(find.text('All 25 placed • Tap any cell to remove'), findsOneWidget);

    final lockBtn = find.text('READY — LOCK BOARD');
    await tester.ensureVisible(lockBtn);
    await tester.pumpAndSettle();
    await tester.tap(lockBtn);
    await tester.pumpAndSettle();

    // P2 privacy handover in 2P mode
    expect(find.byType(BingoHandoverOverlay), findsOneWidget);
    await tester.tap(find.text('ARRANGE MY BOARD'));
    await tester.pumpAndSettle();
    expect(find.text('PLAYER 2'), findsOneWidget);
  });

  testWidgets('Play vs Computer: full match, rapid-tap guard during bot think, stats saved, and instant rematch',
      (WidgetTester tester) async {
    final controller = createReadyBotController(
      difficulty: BingoBotDifficulty.medium,
      botThinkDelay: const Duration(milliseconds: 60),
      random: Random(42),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: BingoPlaygroundScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    // No privacy handover screen in single-player bot mode
    expect(find.byType(BingoHandoverOverlay), findsNothing);
    expect(find.text('YOUR TURN'), findsOneWidget);
    expect(find.text('Bot (Medium): 0/5'), findsOneWidget);

    final firstBoard = controller.activePlayerView.myBoard!.board;

    // Tap cell 0 -> triggers human move & bot thinking state
    await tester.tap(find.byKey(const ValueKey('bingo_cell_0')));
    await tester.pump();
    expect(controller.isBotThinking, isTrue);
    expect(find.text('COMPUTER TURN'), findsOneWidget);

    // Rapid tap on another cell while bot is thinking must be ignored
    await tester.tap(find.byKey(const ValueKey('bingo_cell_1')));
    await tester.pump();
    expect(controller.publicState.calledNumbers.length, 1);

    // Wait for bot thinking delay to finish
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pumpAndSettle();
    expect(controller.isBotThinking, isFalse);
    expect(controller.publicState.calledNumbers.length, 2);

    // Play out the rest of the match until winner/draw modal appears
    int safety = 0;
    while (!controller.isFinished && safety < 25) {
      safety++;
      final view = controller.activePlayerView;
      final called = controller.publicState.calledNumbers.toSet();
      final nextCell = view.myBoard!.board.cells.indexWhere((n) => !called.contains(n));
      final cellFinder = find.byKey(ValueKey('bingo_cell_$nextCell'));
      await tester.ensureVisible(cellFinder);
      await tester.pumpAndSettle();
      await tester.tap(cellFinder);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();
    }

    expect(controller.isFinished, isTrue);
    expect(find.byType(BingoResultModal), findsOneWidget);
    expect(StorageService.instance.getBingoBotPlayed('medium'), 1);

    // Inspect post-match opponent board & play-by-play history
    expect(find.text('Boards'), findsOneWidget);
    expect(find.text('How Played'), findsOneWidget);

    await tester.tap(find.text('Boards'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(BingoResultModal),
        matching: find.byType(BingoBoardGrid),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('How Played'));
    await tester.pumpAndSettle();
    expect(find.text('#1'), findsOneWidget);

    // Tap REMATCH -> instant rematch with fresh boards on BingoPlaygroundScreen
    await tester.tap(find.text('REMATCH'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pumpAndSettle();

    expect(find.byType(BingoResultModal), findsNothing);
    expect(find.byType(BingoPlaygroundScreen), findsOneWidget);
    expect(controller.phase, BingoMatchPhase.playing);
    final rematchBoard = controller.activePlayerView.myBoard!.board;
    expect(rematchBoard, isNot(equals(firstBoard)));
    // Starter alternated to bot, so bot already made opening move (1 call) or waiting
    expect(controller.publicState.startingPlayerId, BingoEngine.defaultPlayer2Id);

    controller.dispose();
  });

  testWidgets('Exiting during bot thinking delay cancels pending bot timer cleanly',
      (WidgetTester tester) async {
    final controller = createReadyBotController(
      difficulty: BingoBotDifficulty.easy,
      botThinkDelay: const Duration(seconds: 2),
      random: Random(7),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute(
                      builder: (_) => BingoPlaygroundScreen(controller: controller),
                    ),
                  );
                },
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();

    // Trigger human move -> bot timer starts (2s)
    await tester.tap(find.byKey(const ValueKey('bingo_cell_0')));
    await tester.pump();
    expect(controller.isBotThinking, isTrue);
    expect(controller.publicState.calledNumbers.length, 1);

    // Exit mid-bot-turn (use bounded pumps because spinner animates while bot thinks)
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Exit Match?'), findsOneWidget);
    await tester.tap(find.text('Exit Match'));
    await tester.pumpAndSettle();

    // Advance past original 2s timer; cancelled bot must not execute another move
    await tester.pump(const Duration(milliseconds: 2500));
    expect(controller.isBotThinking, isFalse);
    expect(controller.publicState.calledNumbers.length, 1);

    controller.dispose();
  });

  testWidgets('Two-player regression: complete match flow, privacy handover, winner & rematch',
      (WidgetTester tester) async {
    final p1Board = BingoBoard.fromCells(List<int>.generate(25, (i) => i + 1));
    final p2Board = BingoBoard.fromCells([
      21, 1, 2, 3, 4,
      5, 6, 7, 22, 8,
      9, 23, 10, 11, 12,
      13, 14, 15, 16, 24,
      17, 18, 25, 19, 20,
    ]);
    final controller = createReady2PController(p1Board: p1Board, p2Board: p2Board);

    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: BingoPlaygroundScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BingoHandoverOverlay), findsOneWidget);
    await tester.tap(find.text('REVEAL MY BOARD'));
    await tester.pumpAndSettle();

    for (int n = 1; n <= 20; n++) {
      final idx = controller.activePlayerView.myBoard!.board.indexOfNumber(n);
      final cellFinder = find.byKey(ValueKey('bingo_cell_$idx'));
      await tester.ensureVisible(cellFinder);
      await tester.pumpAndSettle();
      await tester.tap(cellFinder);
      await tester.pumpAndSettle();

      final handoverBtn = find.byIcon(Icons.visibility_off_rounded);
      await tester.ensureVisible(handoverBtn);
      await tester.pumpAndSettle();
      await tester.tap(handoverBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.text('REVEAL MY BOARD'));
      await tester.pumpAndSettle();
    }

    final winIdx = controller.activePlayerView.myBoard!.board.indexOfNumber(21);
    final winCell = find.byKey(ValueKey('bingo_cell_$winIdx'));
    await tester.ensureVisible(winCell);
    await tester.pumpAndSettle();
    await tester.tap(winCell);
    await tester.pumpAndSettle();

    expect(find.byType(BingoResultModal), findsOneWidget);
    expect(find.text('Player 1 Wins!'), findsOneWidget);
    expect(StorageService.instance.bingoMatchesPlayed, 1);

    await tester.tap(find.text('REMATCH'));
    await tester.pumpAndSettle();

    expect(find.byType(BingoSetupScreen), findsOneWidget);
    expect(controller.phase, BingoMatchPhase.setup);

    controller.dispose();
  });

  testWidgets('Responsive layouts have zero overflow on compact phone and tablet',
      (WidgetTester tester) async {
    final p1Board = BingoBoard.fromCells(List<int>.generate(25, (i) => i + 1));
    final p2Board = BingoBoard.fromCells(List<int>.generate(25, (i) => 25 - i));

    for (final size in [const Size(360, 640), const Size(800, 1280)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      final controller = createReady2PController(p1Board: p1Board, p2Board: p2Board);
      controller.revealPlayBoard();

      await tester.pumpWidget(
        MaterialApp(
          theme: GameTheme.lightTheme,
          home: BingoPlaygroundScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(BingoBoardGrid), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Exit Match?'), findsOneWidget);

      await tester.tap(find.text('Continue Match'));
      await tester.pumpAndSettle();
      expect(find.text('Exit Match?'), findsNothing);

      controller.dispose();
    }

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  testWidgets('Full Lobby -> Setup -> Start Match -> Playground flow works without controller disposal errors',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: const BingoLobbyScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Launch Play vs Computer from Lobby
    final playBotBtn = find.text('PLAY VS COMPUTER');
    await tester.scrollUntilVisible(playBotBtn, 200);
    await tester.pumpAndSettle();
    await tester.tap(playBotBtn);
    await tester.pumpAndSettle();

    expect(find.byType(BingoSetupScreen), findsOneWidget);

    // 2. Fill board via Shuffle and tap READY — START MATCH
    await tester.tap(find.text('Shuffle'));
    await tester.pumpAndSettle();

    final startBtn = find.text('READY — START MATCH');
    await tester.ensureVisible(startBtn);
    await tester.pumpAndSettle();
    await tester.tap(startBtn);
    await tester.pumpAndSettle();

    // 3. Verify BingoPlaygroundScreen renders cleanly and human can call a number
    expect(find.byType(BingoPlaygroundScreen), findsOneWidget);
    expect(find.text('YOUR TURN'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bingo_cell_0')));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('2/25'), findsOneWidget);

    // 4. Exit back to Lobby cleanly
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exit Match'));
    await tester.pumpAndSettle();

    expect(find.byType(BingoLobbyScreen), findsOneWidget);
  });
}
