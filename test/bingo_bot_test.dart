import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xweet_games/core/services/storage_service.dart';
import 'package:xweet_games/features/bingo/engine/bingo_engine_library.dart';
import 'package:xweet_games/features/bingo/logic/bingo_game_controller.dart';

void main() {
  const engine = BingoEngine();
  const bot = BingoBot();

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.init();
  });

  group('Manual board arrangement controller UX', () {
    test('places sequential numbers 1..25, removes tapped occupied cell, and reuses smallest unused number', () {
      final controller = BingoGameController();

      expect(controller.nextDraftNumber, 1);
      expect(controller.draftValidation.placedCount, 0);
      expect(controller.isDraftReady, isFalse);

      // Place 1, 2, 3
      controller.tapSetupCell(0);
      controller.tapSetupCell(1);
      controller.tapSetupCell(2);
      expect(controller.draftCells[0], 1);
      expect(controller.draftCells[1], 2);
      expect(controller.draftCells[2], 3);
      expect(controller.nextDraftNumber, 4);

      // Tap occupied cell 1 (value 2) -> removes 2 without shifting 1 or 3
      controller.tapSetupCell(1);
      expect(controller.draftCells[0], 1);
      expect(controller.draftCells[1], isNull);
      expect(controller.draftCells[2], 3);
      expect(controller.draftValidation.placedCount, 2);
      expect(controller.nextDraftNumber, 2);

      // Next empty cell tapped receives smallest unused number (2), then 4
      controller.tapSetupCell(10);
      expect(controller.draftCells[10], 2);
      expect(controller.nextDraftNumber, 4);

      controller.tapSetupCell(11);
      expect(controller.draftCells[11], 4);
      expect(controller.draftCells[0], 1);
      expect(controller.draftCells[2], 3);

      // Shuffle completes 25/25 and enables ready; Clear resets to 0/25
      controller.shuffleDraft();
      expect(controller.isDraftReady, isTrue);
      expect(controller.draftValidation.placedCount, 25);

      controller.clearDraft();
      expect(controller.isDraftReady, isFalse);
      expect(controller.draftValidation.placedCount, 0);
      expect(controller.nextDraftNumber, 1);

      controller.dispose();
    });
  });

  group('BingoBot decision making & privacy guarantee', () {
    test('Easy bot only selects uncalled numbers', () {
      final board = BingoBoard.fromCells(List<int>.generate(25, (i) => i + 1));
      var match = engine.createMatch(player2IsBot: true);
      match = engine.submitPlayerBoard(match, playerId: 'p1', board: board).state;
      match = engine.submitPlayerBoard(match, playerId: 'p2', board: board).state;

      final called = <int>{};
      for (int n = 1; n <= 10; n++) {
        final turn = match.publicState.currentTurnPlayerId;
        match = engine.callNumber(match, playerId: turn, number: n).state;
        called.add(n);
      }

      for (int i = 0; i < 20; i++) {
        final pick = bot.chooseNumber(
          match.viewFor('p2'),
          BingoBotDifficulty.easy,
          random: Random(i),
        );
        expect(pick, inInclusiveRange(1, 25));
        expect(called.contains(pick), isFalse);
      }
    });

    test('Medium bot prioritizes completing its 1-away line', () {
      final botBoard = BingoBoard.fromCells(List<int>.generate(25, (i) => i + 1));
      final humanBoard = BingoBoard.fromCells(List<int>.generate(25, (i) => 25 - i));

      var match = engine.createMatch(player2IsBot: true);
      match = engine.submitPlayerBoard(match, playerId: 'p1', board: humanBoard).state;
      match = engine.submitPlayerBoard(match, playerId: 'p2', board: botBoard).state;

      // Call 1, 2, 3, 4 on row 0 (leaving 5 as the 1-away completion)
      for (final n in [1, 10, 2, 11, 3, 12, 4]) {
        final turn = match.publicState.currentTurnPlayerId;
        match = engine.callNumber(match, playerId: turn, number: n).state;
      }

      expect(match.publicState.currentTurnPlayerId, 'p2');
      final pick = bot.chooseNumber(
        match.viewFor('p2'),
        BingoBotDifficulty.medium,
        random: Random(1),
      );
      expect(pick, 5);
    });

    test('Hard bot takes immediate 5-line win and prefers multi-line intersection forks', () {
      final botBoard = BingoBoard.fromCells(List<int>.generate(25, (i) => i + 1));
      // Spread 21..25 across all rows/cols/diags on humanBoard so human has 0 lines.
      final humanBoard = BingoBoard.fromCells([
        21, 1, 2, 3, 4,
        5, 6, 7, 22, 8,
        9, 23, 10, 11, 12,
        13, 14, 15, 16, 24,
        17, 18, 25, 19, 20,
      ]);

      var match = engine.createMatch(player2IsBot: true);
      match = engine.submitPlayerBoard(match, playerId: 'p1', board: humanBoard).state;
      match = engine.submitPlayerBoard(match, playerId: 'p2', board: botBoard).state;

      for (final n in [
        1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
        17, 18, 19, 20,
      ]) {
        final turn = match.publicState.currentTurnPlayerId;
        match = engine.callNumber(match, playerId: turn, number: n).state;
      }
      // After 19 calls it is p2's turn with 3 lines; #25 completes both col_4 & diag_main (5 lines win!).
      expect(match.publicState.currentTurnPlayerId, 'p2');
      expect(match.publicState.players['p2']!.completedLineCount, 3);

      final pick = bot.chooseNumber(
        match.viewFor('p2'),
        BingoBotDifficulty.hard,
        random: Random(3),
      );
      expect(pick, 25);
    });

    test('bot decisions never depend on the human player private board', () {
      final botBoard = BingoBoard.generateRandom(random: Random(101));
      final humanBoardA = BingoBoard.fromCells(List<int>.generate(25, (i) => i + 1));
      final humanBoardB = BingoBoard.generateRandom(random: Random(999));

      for (final difficulty in BingoBotDifficulty.values) {
        var matchA = engine.createMatch(matchId: 'a', player2IsBot: true);
        matchA = engine.submitPlayerBoard(matchA, playerId: 'p1', board: humanBoardA).state;
        matchA = engine.submitPlayerBoard(matchA, playerId: 'p2', board: botBoard).state;

        var matchB = engine.createMatch(matchId: 'b', player2IsBot: true);
        matchB = engine.submitPlayerBoard(matchB, playerId: 'p1', board: humanBoardB).state;
        matchB = engine.submitPlayerBoard(matchB, playerId: 'p2', board: botBoard).state;

        for (final n in [3, 9, 14, 19, 25]) {
          final turn = matchA.publicState.currentTurnPlayerId;
          matchA = engine.callNumber(matchA, playerId: turn, number: n).state;
          matchB = engine.callNumber(matchB, playerId: turn, number: n).state;
        }

        final pickA = bot.chooseNumber(matchA.viewFor('p2'), difficulty, random: Random(7));
        final pickB = bot.chooseNumber(matchB.viewFor('p2'), difficulty, random: Random(7));
        expect(pickA, equals(pickB));
      }
    });

    test('full simulated matches vs Easy, Medium, and Hard bots always terminate validly without duplicates', () {
      for (final difficulty in BingoBotDifficulty.values) {
        for (int seed = 0; seed < 5; seed++) {
          final rng = Random(seed + difficulty.index * 100);
          var match = engine.createMatch(player2IsBot: true);
          match = engine
              .submitPlayerBoard(
                match,
                playerId: 'p1',
                board: BingoBoard.generateRandom(random: rng),
              )
              .state;
          match = engine
              .submitPlayerBoard(
                match,
                playerId: 'p2',
                board: BingoBoard.generateRandom(random: rng),
              )
              .state;

          while (!match.publicState.isFinished) {
            final turn = match.publicState.currentTurnPlayerId;
            final view = match.viewFor(turn);
            final number = turn == 'p2'
                ? bot.chooseNumber(view, difficulty, random: rng)
                : bot.chooseNumber(view, BingoBotDifficulty.easy, random: rng);

            final outcome = engine.callNumber(match, playerId: turn, number: number);
            expect(outcome.isSuccess, isTrue, reason: outcome.errorMessage);
            match = outcome.state;
          }

          expect(match.publicState.phase, BingoMatchPhase.finished);
          expect(match.publicState.result, isNotNull);
          expect(
            match.publicState.calledNumbers.toSet().length,
            match.publicState.calledNumbers.length,
          );
        }
      }
    });
  });

  group('Bot statistics persistence separated by difficulty', () {
    test('records wins, losses, and draws per difficulty independently', () async {
      await StorageService.instance.recordBingoBotMatch(
        difficultyName: 'easy',
        isDraw: false,
        humanWon: true,
      );
      await StorageService.instance.recordBingoBotMatch(
        difficultyName: 'hard',
        isDraw: false,
        humanWon: false,
      );
      await StorageService.instance.recordBingoBotMatch(
        difficultyName: 'hard',
        isDraw: true,
        humanWon: false,
      );

      expect(StorageService.instance.getBingoBotPlayed('easy'), 1);
      expect(StorageService.instance.getBingoBotWins('easy'), 1);
      expect(StorageService.instance.getBingoBotLosses('easy'), 0);

      expect(StorageService.instance.getBingoBotPlayed('hard'), 2);
      expect(StorageService.instance.getBingoBotWins('hard'), 0);
      expect(StorageService.instance.getBingoBotLosses('hard'), 1);
      expect(StorageService.instance.getBingoBotDraws('hard'), 1);

      expect(StorageService.instance.getBingoBotPlayed('medium'), 0);

      await StorageService.instance.resetAllScores();
      expect(StorageService.instance.getBingoBotPlayed('easy'), 0);
      expect(StorageService.instance.getBingoBotPlayed('hard'), 0);
    });
  });
}
