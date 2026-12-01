import 'dart:math';

/// Exception thrown when constructing a [BingoBoard] with invalid cells.
class BingoValidationException implements Exception {
  final String message;

  const BingoValidationException(this.message);

  @override
  String toString() => 'BingoValidationException: $message';
}

/// Structured result for validating a complete or partial 5x5 Bingo board.
class BingoBoardValidation {
  final bool isValid;
  final String? errorMessage;
  final List<int> missingNumbers;
  final List<int> duplicateNumbers;
  final List<int> outOfRangeNumbers;
  final int placedCount;
  final int? nextAvailableNumber;

  const BingoBoardValidation({
    required this.isValid,
    this.errorMessage,
    required this.missingNumbers,
    required this.duplicateNumbers,
    required this.outOfRangeNumbers,
    required this.placedCount,
    this.nextAvailableNumber,
  });
}

/// Immutable 5x5 Bingo board containing unique integers 1..25 in row-major order.
class BingoBoard {
  static const int gridSize = 5;
  static const int cellCount = 25;
  static const int minNumber = 1;
  static const int maxNumber = 25;
  static const int linesToWin = 5;

  final List<int> cells;

  BingoBoard._(List<int> cells) : cells = List<int>.unmodifiable(cells);

  /// Creates a validated [BingoBoard] from 25 row-major numbers (1..25).
  factory BingoBoard.fromCells(List<int> cells) {
    final validation = validate(cells);
    if (!validation.isValid) {
      throw BingoValidationException(
        validation.errorMessage ?? 'Invalid Bingo board configuration.',
      );
    }
    return BingoBoard._(cells);
  }

  /// Generates a uniformly shuffled 5x5 Bingo board using Fisher-Yates.
  factory BingoBoard.generateRandom({Random? random}) {
    final rng = random ?? Random();
    final numbers = List<int>.generate(cellCount, (i) => i + minNumber);
    for (int i = numbers.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final temp = numbers[i];
      numbers[i] = numbers[j];
      numbers[j] = temp;
    }
    return BingoBoard._(numbers);
  }

  /// Deserializes a board from JSON (`{"cells": [...]}`).
  factory BingoBoard.fromJson(Map<String, dynamic> json) {
    final raw = json['cells'];
    if (raw is! List) {
      throw const BingoValidationException('Board JSON must include a cells list.');
    }
    final parsed = raw.map((item) {
      if (item is int) return item;
      if (item is num) return item.toInt();
      throw const BingoValidationException('Board cells must be integers.');
    }).toList();
    return BingoBoard.fromCells(parsed);
  }

  /// Validates a complete 25-cell arrangement of numbers 1..25.
  static BingoBoardValidation validate(List<int> cells) {
    if (cells.length != cellCount) {
      return BingoBoardValidation(
        isValid: false,
        errorMessage: 'Board must contain exactly $cellCount cells (got ${cells.length}).',
        missingNumbers: const [],
        duplicateNumbers: const [],
        outOfRangeNumbers: const [],
        placedCount: cells.length,
      );
    }

    final seen = <int>{};
    final duplicates = <int>{};
    final outOfRange = <int>{};

    for (final value in cells) {
      if (value < minNumber || value > maxNumber) {
        outOfRange.add(value);
      } else if (!seen.add(value)) {
        duplicates.add(value);
      }
    }

    final missing = <int>[
      for (int n = minNumber; n <= maxNumber; n++)
        if (!seen.contains(n)) n,
    ];

    String? error;
    if (outOfRange.isNotEmpty) {
      error = 'Numbers must be between $minNumber and $maxNumber.';
    } else if (duplicates.isNotEmpty) {
      error = 'Duplicate numbers found: ${duplicates.toList()..sort()}.';
    } else if (missing.isNotEmpty) {
      error = 'Missing numbers: $missing.';
    }

    return BingoBoardValidation(
      isValid: error == null,
      errorMessage: error,
      missingNumbers: List<int>.unmodifiable(missing),
      duplicateNumbers: List<int>.unmodifiable(duplicates.toList()..sort()),
      outOfRangeNumbers: List<int>.unmodifiable(outOfRange.toList()..sort()),
      placedCount: cells.length,
      nextAvailableNumber: missing.isEmpty ? null : missing.first,
    );
  }

  /// Validates a partially filled 25-slot board during manual setup.
  static BingoBoardValidation validatePartial(List<int?> cells) {
    if (cells.length != cellCount) {
      return BingoBoardValidation(
        isValid: false,
        errorMessage: 'Setup grid must have $cellCount slots.',
        missingNumbers: const [],
        duplicateNumbers: const [],
        outOfRangeNumbers: const [],
        placedCount: cells.whereType<int>().length,
      );
    }

    final seen = <int>{};
    final duplicates = <int>{};
    final outOfRange = <int>{};
    int placed = 0;

    for (final value in cells) {
      if (value == null) continue;
      placed++;
      if (value < minNumber || value > maxNumber) {
        outOfRange.add(value);
      } else if (!seen.add(value)) {
        duplicates.add(value);
      }
    }

    final missing = <int>[
      for (int n = minNumber; n <= maxNumber; n++)
        if (!seen.contains(n)) n,
    ];

    String? error;
    if (outOfRange.isNotEmpty) {
      error = 'Numbers must be between $minNumber and $maxNumber.';
    } else if (duplicates.isNotEmpty) {
      error = 'Duplicate numbers found: ${duplicates.toList()..sort()}.';
    } else if (missing.isNotEmpty) {
      error = '${missing.length} numbers remaining to place.';
    }

    return BingoBoardValidation(
      isValid: error == null && placed == cellCount,
      errorMessage: error,
      missingNumbers: List<int>.unmodifiable(missing),
      duplicateNumbers: List<int>.unmodifiable(duplicates.toList()..sort()),
      outOfRangeNumbers: List<int>.unmodifiable(outOfRange.toList()..sort()),
      placedCount: placed,
      nextAvailableNumber: missing.isEmpty ? null : missing.first,
    );
  }

  /// Returns the number at zero-based [row] and [col].
  int numberAt(int row, int col) {
    RangeError.checkValueInInterval(row, 0, gridSize - 1, 'row');
    RangeError.checkValueInInterval(col, 0, gridSize - 1, 'col');
    return cells[row * gridSize + col];
  }

  /// Returns the zero-based cell index (0..24) of [number], or -1 if invalid.
  int indexOfNumber(int number) => cells.indexOf(number);

  /// Returns the 5 numbers in [row] (0..4).
  List<int> rowNumbers(int row) {
    RangeError.checkValueInInterval(row, 0, gridSize - 1, 'row');
    final start = row * gridSize;
    return List<int>.unmodifiable(cells.sublist(start, start + gridSize));
  }

  Map<String, dynamic> toJson() => {
        'cells': cells,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! BingoBoard || other.cells.length != cells.length) return false;
    for (int i = 0; i < cells.length; i++) {
      if (other.cells[i] != cells[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(cells);
}
