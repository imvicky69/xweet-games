import 'bingo_board.dart';

/// Classification of the 12 winning/scoring lines on a 5x5 Bingo board.
enum BingoLineType {
  row,
  column,
  diagonal,
}

/// Immutable descriptor for one of the 12 lines on a 5x5 Bingo board.
class BingoLine {
  final String id;
  final BingoLineType type;
  final int index;
  final List<int> cellIndices;
  final String label;

  const BingoLine({
    required this.id,
    required this.type,
    required this.index,
    required this.cellIndices,
    required this.label,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'index': index,
        'cellIndices': cellIndices,
        'label': label,
      };

  factory BingoLine.fromJson(Map<String, dynamic> json) {
    return BingoLine(
      id: json['id'] as String,
      type: BingoLineType.values.byName(json['type'] as String),
      index: (json['index'] as num).toInt(),
      cellIndices: List<int>.unmodifiable(
        (json['cellIndices'] as List).map((e) => (e as num).toInt()),
      ),
      label: json['label'] as String,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is BingoLine && other.id == id);

  @override
  int get hashCode => id.hashCode;
}

/// Detects completed rows, columns, and diagonals across all 12 Bingo lines.
class BingoLineDetector {
  BingoLineDetector._();

  static const List<BingoLine> allLines = [
    // 5 Horizontal Rows
    BingoLine(
      id: 'row_0',
      type: BingoLineType.row,
      index: 0,
      cellIndices: [0, 1, 2, 3, 4],
      label: 'Row 1',
    ),
    BingoLine(
      id: 'row_1',
      type: BingoLineType.row,
      index: 1,
      cellIndices: [5, 6, 7, 8, 9],
      label: 'Row 2',
    ),
    BingoLine(
      id: 'row_2',
      type: BingoLineType.row,
      index: 2,
      cellIndices: [10, 11, 12, 13, 14],
      label: 'Row 3',
    ),
    BingoLine(
      id: 'row_3',
      type: BingoLineType.row,
      index: 3,
      cellIndices: [15, 16, 17, 18, 19],
      label: 'Row 4',
    ),
    BingoLine(
      id: 'row_4',
      type: BingoLineType.row,
      index: 4,
      cellIndices: [20, 21, 22, 23, 24],
      label: 'Row 5',
    ),

    // 5 Vertical Columns
    BingoLine(
      id: 'col_0',
      type: BingoLineType.column,
      index: 0,
      cellIndices: [0, 5, 10, 15, 20],
      label: 'Col 1',
    ),
    BingoLine(
      id: 'col_1',
      type: BingoLineType.column,
      index: 1,
      cellIndices: [1, 6, 11, 16, 21],
      label: 'Col 2',
    ),
    BingoLine(
      id: 'col_2',
      type: BingoLineType.column,
      index: 2,
      cellIndices: [2, 7, 12, 17, 22],
      label: 'Col 3',
    ),
    BingoLine(
      id: 'col_3',
      type: BingoLineType.column,
      index: 3,
      cellIndices: [3, 8, 13, 18, 23],
      label: 'Col 4',
    ),
    BingoLine(
      id: 'col_4',
      type: BingoLineType.column,
      index: 4,
      cellIndices: [4, 9, 14, 19, 24],
      label: 'Col 5',
    ),

    // 2 Diagonals
    BingoLine(
      id: 'diag_main',
      type: BingoLineType.diagonal,
      index: 0,
      cellIndices: [0, 6, 12, 18, 24],
      label: 'Main Diagonal',
    ),
    BingoLine(
      id: 'diag_anti',
      type: BingoLineType.diagonal,
      index: 1,
      cellIndices: [4, 8, 12, 16, 20],
      label: 'Anti Diagonal',
    ),
  ];

  /// Returns all completed [BingoLine]s on [board] given [calledNumbers].
  static List<BingoLine> detectCompletedLines(
    BingoBoard board,
    Set<int> calledNumbers,
  ) {
    final completed = <BingoLine>[];
    for (final line in allLines) {
      bool allCrossed = true;
      for (final cellIndex in line.cellIndices) {
        if (!calledNumbers.contains(board.cells[cellIndex])) {
          allCrossed = false;
          break;
        }
      }
      if (allCrossed) {
        completed.add(line);
      }
    }
    return List<BingoLine>.unmodifiable(completed);
  }

  /// Returns the set of cell indices (0..24) belonging to any completed line.
  static Set<int> completedCellIndices(List<BingoLine> completedLines) {
    final indices = <int>{};
    for (final line in completedLines) {
      indices.addAll(line.cellIndices);
    }
    return Set<int>.unmodifiable(indices);
  }

  /// Returns lines present in [after] that were not present in [before].
  static List<BingoLine> newlyCompletedLines({
    required List<BingoLine> before,
    required List<BingoLine> after,
  }) {
    final beforeIds = before.map((l) => l.id).toSet();
    return List<BingoLine>.unmodifiable(
      after.where((line) => !beforeIds.contains(line.id)),
    );
  }
}
