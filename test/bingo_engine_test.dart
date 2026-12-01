import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:xweet_games/features/bingo/engine/bingo_engine_library.dart';

void main() {
  const engine = BingoEngine();

  BingoBoard sequentialBoard() =>
      BingoBoard.fromCells(List<int>.generate(25, (i) => i + 1));

  BingoBoard reversedBoard() =>
      BingoBoard.fromCells(List<int>.generate(25, (i) => 25 - i));

  group('BingoBoard validation and generation', () {
    test('accepts valid 1..25 arrangement and supports row/index queries', () {
      final board = sequentialBoard();
      expect(board.cells.length, 25);
      expect(board.numberAt(0, 0), 1);
      expect(board.numberAt(2, 2), 13);
      expect(board.numberAt(4, 4), 25);
      expect(board.indexOfNumber(13), 12);
      expect(board.rowNumbers(1), [6, 7, 8, 9, 10]);
      expect(() => board.cells[0] = 99, throwsUnsupportedError);
    });

    test('rejects wrong length, duplicates, and out-of-range numbers', () {
      final tooShort = BingoBoard.validate(List<int>.generate(24, (i) => i + 1));
      expect(tooShort.isValid, isFalse);

      final withDup = List<int>.generate(25, (i) => i + 1)..[24] = 1;
      final dupResult = BingoBoard.validate(withDup);
      expect(dupResult.isValid, isFalse);
      expect(dupResult.duplicateNumbers, contains(1));
      expect(dupResult.missingNumbers, contains(25));

      final outOfRange = List<int>.generate(25, (i) => i + 1)..[0] = 26;
      final rangeResult = BingoBoard.validate(outOfRange);
      expect(rangeResult.isValid, isFalse);
      expect(rangeResult.outOfRangeNumbers, contains(26));

      expect(() => BingoBoard.fromCells(withDup), throwsA(isA<BingoValidationException>()));
    });

    test('partial validation tracks placed count and next available number', () {
      final partial = List<int?>.filled(25, null);
      partial[0] = 1;
      partial[4] = 2;
      partial[12] = 5;

      final res = BingoBoard.validatePartial(partial);
      expect(res.isValid, isFalse);
      expect(res.placedCount, 3);
      expect(res.nextAvailableNumber, 3);
      expect(res.missingNumbers.length, 22);
    });

    test('randomized generation covers 1..25 and is deterministic when seeded', () {
      final b1 = BingoBoard.generateRandom(random: Random(42));
      final b2 = BingoBoard.generateRandom(random: Random(42));
      final b3 = BingoBoard.generateRandom(random: Random(99));

      expect(b1, equals(b2));
      expect(b1, isNot(equals(b3)));
      expect(BingoBoard.validate(b1.cells).isValid, isTrue);
      expect(b1.cells.toSet().length, 25);
    });
  });

  group('BingoLineDetector — all 12 lines & overlaps', () {
    test('detects each of the 12 lines individually', () {
      final board = sequentialBoard();
      expect(BingoLineDetector.allLines.length, 12);

      for (final expectedLine in BingoLineDetector.allLines) {
        final called = expectedLine.cellIndices.map((idx) => board.cells[idx]).toSet();
        final detected = BingoLineDetector.detectCompletedLines(board, called);
        expect(detected, equals([expectedLine]), reason: 'Failed for ${expectedLine.id}');
      }
    });

    test('detects overlapping lines and multiple simultaneous completions', () {
      final board = sequentialBoard();
      // Complete Row 3 (11..15) minus center 13, Col 3 (3,8,13,18,23) minus 13,
      // Main diag (1,7,13,19,25) minus 13, Anti diag (5,9,13,17,21) minus 13.
      final beforeCenter = <int>{
        11, 12, 14, 15, // row 2 without 13
        3, 8, 18, 23, // col 2 without 13
        1, 7, 19, 25, // main diag without 13
        5, 9, 17, 21, // anti diag without 13
      };

      final before = BingoLineDetector.detectCompletedLines(board, beforeCenter);
      expect(before, isEmpty);

      final after = BingoLineDetector.detectCompletedLines(board, {...beforeCenter, 13});
      final gained = BingoLineDetector.newlyCompletedLines(before: before, after: after);
      expect(gained.length, 4);
      expect(
        gained.map((l) => l.id),
        containsAll(['row_2', 'col_2', 'diag_main', 'diag_anti']),
      );
    });
  });

  group('BingoEngine — match lifecycle, turns, invalid moves, win & draw', () {
    test('rejects moves before both boards are submitted', () {
      var match = engine.createMatch(matchId: 'm1');
      expect(match.publicState.phase, BingoMatchPhase.setup);

      final earlyCall = engine.callNumber(match, playerId: 'p1', number: 1);
      expect(earlyCall.isSuccess, isFalse);
      expect(earlyCall.error, BingoMoveError.matchNotActive);

      final p1Submit = engine.submitPlayerBoard(match, playerId: 'p1', board: sequentialBoard());
      expect(p1Submit.isSuccess, isTrue);
      match = p1Submit.state;
      expect(match.publicState.phase, BingoMatchPhase.setup);

      // Duplicate board submission for p1 rejected
      final dupSubmit = engine.submitPlayerBoard(match, playerId: 'p1', board: sequentialBoard());
      expect(dupSubmit.isSuccess, isFalse);
      expect(dupSubmit.error, BingoMoveError.alreadyReady);

      final p2Submit = engine.submitPlayerBoard(match, playerId: 'p2', board: reversedBoard());
      expect(p2Submit.isSuccess, isTrue);
      match = p2Submit.state;
      expect(match.publicState.phase, BingoMatchPhase.playing);
      expect(match.publicState.currentTurnPlayerId, 'p1');
    });

    test('enforces turns and rejects duplicate, invalid, and out-of-turn calls', () {
      var match = engine.createMatch(matchId: 'm2');
      match = engine.submitPlayerBoard(match, playerId: 'p1', board: sequentialBoard()).state;
      match = engine.submitPlayerBoard(match, playerId: 'p2', board: reversedBoard()).state;

      // Out-of-turn call
      final wrongTurn = engine.callNumber(match, playerId: 'p2', number: 5);
      expect(wrongTurn.isSuccess, isFalse);
      expect(wrongTurn.error, BingoMoveError.notPlayersTurn);

      // Out-of-range numbers
      final zeroCall = engine.callNumber(match, playerId: 'p1', number: 0);
      expect(zeroCall.isSuccess, isFalse);
      expect(zeroCall.error, BingoMoveError.invalidNumber);

      final highCall = engine.callNumber(match, playerId: 'p1', number: 26);
      expect(highCall.isSuccess, isFalse);
      expect(highCall.error, BingoMoveError.invalidNumber);

      // Valid P1 call
      final p1Call = engine.callNumber(match, playerId: 'p1', number: 1);
      expect(p1Call.isSuccess, isTrue);
      match = p1Call.state;
      expect(match.publicState.calledNumbers, [1]);
      expect(match.publicState.currentTurnPlayerId, 'p2');

      // Duplicate call by P2
      final dupCall = engine.callNumber(match, playerId: 'p2', number: 1);
      expect(dupCall.isSuccess, isFalse);
      expect(dupCall.error, BingoMoveError.numberAlreadyCalled);
    });

    test('detects single-player win at 5 lines and rejects subsequent moves', () {
      // P1 has sequential 1..25; P2 spreads 21..25 across every row, col, and diagonal
      // so P2 has 0 lines while P1 completes rows 1..4 on 1..20 and wins on 21.
      final p1Board = sequentialBoard();
      final p2Controlled = BingoBoard.fromCells([
        21, 1, 2, 3, 4,
        5, 6, 7, 22, 8,
        9, 23, 10, 11, 12,
        13, 14, 15, 16, 24,
        17, 18, 25, 19, 20,
      ]);

      var match = engine.createMatch(matchId: 'm_win_clean');
      match = engine.submitPlayerBoard(match, playerId: 'p1', board: p1Board).state;
      match = engine.submitPlayerBoard(match, playerId: 'p2', board: p2Controlled).state;

      for (int n = 1; n <= 20; n++) {
        final turnPlayer = match.publicState.currentTurnPlayerId;
        final res = engine.callNumber(match, playerId: turnPlayer, number: n);
        expect(res.isSuccess, isTrue);
        match = res.state;
        expect(match.publicState.phase, BingoMatchPhase.playing);
      }

      // Now P1 has 4 lines (row_0..row_3), P2 has 0 lines. P1's turn to call 21.
      expect(match.publicState.players['p1']!.completedLineCount, 4);
      expect(match.publicState.players['p2']!.completedLineCount, 0);
      expect(match.publicState.currentTurnPlayerId, 'p1');

      final winCall = engine.callNumber(match, playerId: 'p1', number: 21);
      expect(winCall.isSuccess, isTrue);
      match = winCall.state;

      expect(match.publicState.phase, BingoMatchPhase.finished);
      expect(match.publicState.result, isNotNull);
      expect(match.publicState.result!.isDraw, isFalse);
      expect(match.publicState.result!.winnerId, 'p1');
      expect(match.publicState.result!.winningNumber, 21);
      expect(match.publicState.players['p1']!.bingoLettersUnlocked, 5);

      // Moves after completion must be rejected
      final afterEnd = engine.callNumber(match, playerId: 'p2', number: 22);
      expect(afterEnd.isSuccess, isFalse);
      expect(afterEnd.error, BingoMoveError.matchAlreadyFinished);
    });

    test('declares a draw when both players reach 5 lines on the same move', () {
      // Identical boards guarantee both players reach 5 lines on the exact same call.
      final board = sequentialBoard();
      var match = engine.createMatch(matchId: 'm_draw');
      match = engine.submitPlayerBoard(match, playerId: 'p1', board: board).state;
      match = engine.submitPlayerBoard(match, playerId: 'p2', board: board).state;

      // Call 1..20 (each has 4 lines), then 21 completes col_0 (5th line) for both simultaneously.
      for (int n = 1; n <= 21; n++) {
        final turnPlayer = match.publicState.currentTurnPlayerId;
        final outcome = engine.callNumber(match, playerId: turnPlayer, number: n);
        expect(outcome.isSuccess, isTrue);
        match = outcome.state;
      }

      expect(match.publicState.phase, BingoMatchPhase.finished);
      expect(match.publicState.result!.isDraw, isTrue);
      expect(match.publicState.result!.winnerId, isNull);
      expect(match.publicState.players['p1']!.hasBingo, isTrue);
      expect(match.publicState.players['p2']!.hasBingo, isTrue);
    });
  });

  group('Public/private separation, JSON serialization, and rematch reset', () {
    test('BingoPlayerView and public JSON do not leak opponent board cells', () {
      final p1Board = sequentialBoard();
      final p2Board = reversedBoard();

      var match = engine.createMatch(matchId: 'm_privacy');
      match = engine.submitPlayerBoard(match, playerId: 'p1', board: p1Board).state;
      match = engine.submitPlayerBoard(match, playerId: 'p2', board: p2Board).state;
      match = engine.callNumber(match, playerId: 'p1', number: 1).state;

      final p1View = match.viewFor('p1');
      expect(p1View.myBoard?.board, equals(p1Board));
      expect(p1View.me?.playerId, 'p1');
      expect(p1View.opponent?.playerId, 'p2');
      expect(p1View.isMyTurn, isFalse);

      final publicJson = jsonEncode(p1View.publicState.toJson());
      expect(publicJson.contains('privateBoards'), isFalse);
      expect(publicJson.contains('"cells"'), isFalse);
      expect(() => match.revealAllBoardsForFinishedMatch(), throwsStateError);
    });

    test('round-trips full BingoMatchState through JSON and resets cleanly for rematch', () {
      var match = engine.createMatch(
        matchId: 'm_json',
        player1Name: 'Alice',
        player2Name: 'Bob',
      );
      match = engine.submitPlayerBoard(match, playerId: 'p1', board: sequentialBoard()).state;
      match = engine.submitPlayerBoard(match, playerId: 'p2', board: reversedBoard()).state;
      match = engine.callNumber(match, playerId: 'p1', number: 7).state;
      match = engine.callNumber(match, playerId: 'p2', number: 13).state;

      final encoded = jsonEncode(match.toJson());
      final restored = BingoMatchState.fromJson(jsonDecode(encoded) as Map<String, dynamic>);

      expect(restored.publicState.matchId, 'm_json');
      expect(restored.publicState.calledNumbers, [7, 13]);
      expect(restored.publicState.callHistory.length, 2);
      expect(restored.publicState.callHistory.first.playerId, 'p1');
      expect(restored.publicState.callHistory.first.number, 7);
      expect(restored.publicState.currentTurnPlayerId, 'p1');
      expect(restored.publicState.players['p1']!.displayName, 'Alice');
      expect(restored.privateBoards['p1'], equals(sequentialBoard()));
      expect(restored.privateBoards['p2'], equals(reversedBoard()));

      final reset = engine.resetForRematch(restored, alternateStarter: true);
      expect(reset.publicState.phase, BingoMatchPhase.setup);
      expect(reset.publicState.calledNumbers, isEmpty);
      expect(reset.publicState.callHistory, isEmpty);
      expect(reset.publicState.startingPlayerId, 'p2');
      expect(reset.publicState.currentTurnPlayerId, 'p2');
      expect(reset.publicState.result, isNull);
      expect(reset.privateBoards, isEmpty);
      expect(reset.publicState.players['p1']!.isReady, isFalse);
      expect(reset.publicState.players['p2']!.completedLineCount, 0);
    });
  });
}
