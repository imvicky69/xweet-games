import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';

import '../engine/bingo_board.dart';
import '../engine/bingo_line.dart';

/// Interactive 5x5 grid supporting both board setup and active gameplay.
class BingoBoardGrid extends StatelessWidget {
  final List<int?> cells;
  final Set<int> calledNumbers;
  final List<BingoLine> completedLines;
  final int? lastCalledNumber;
  final int? selectedIndex;
  final bool interactive;
  final ValueChanged<int> onCellTap;

  const BingoBoardGrid({
    super.key,
    required this.cells,
    required this.onCellTap,
    this.calledNumbers = const {},
    this.completedLines = const [],
    this.lastCalledNumber,
    this.selectedIndex,
    this.interactive = true,
  });

  @override
  Widget build(BuildContext context) {
    final completedIndices = BingoLineDetector.completedCellIndices(completedLines);

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: GameColors.surfaceWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: GameColors.borderMuted, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: GameColors.carbon.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: BingoBoard.gridSize,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
              ),
              itemCount: BingoBoard.cellCount,
              itemBuilder: (context, index) {
                final number = cells[index];
                final isCalled = number != null && calledNumbers.contains(number);
                final isInCompletedLine = completedIndices.contains(index);
                final isLastCalled = number != null && number == lastCalledNumber;
                final isSelected = selectedIndex == index;

                return _BingoCellTile(
                  cellIndex: index,
                  number: number,
                  isCalled: isCalled,
                  isInCompletedLine: isInCompletedLine,
                  isLastCalled: isLastCalled,
                  isSelected: isSelected,
                  canTap: interactive && !(number != null && isCalled),
                  onTap: () => onCellTap(index),
                );
              },
            ),
            if (completedLines.isNotEmpty)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _CompletedLinesPainter(completedLines: completedLines),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BingoCellTile extends StatelessWidget {
  final int cellIndex;
  final int? number;
  final bool isCalled;
  final bool isInCompletedLine;
  final bool isLastCalled;
  final bool isSelected;
  final bool canTap;
  final VoidCallback onTap;

  const _BingoCellTile({
    required this.cellIndex,
    required this.number,
    required this.isCalled,
    required this.isInCompletedLine,
    required this.isLastCalled,
    required this.isSelected,
    required this.canTap,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Color borderColor;
    final double borderWidth;
    final Color textColor;

    if (isSelected) {
      bgColor = GameColors.mist.withValues(alpha: 0.45);
      borderColor = GameColors.carbon;
      borderWidth = 2.0;
      textColor = GameColors.carbon;
    } else if (isInCompletedLine) {
      bgColor = GameColors.signalLime;
      borderColor = GameColors.carbon;
      borderWidth = 1.6;
      textColor = GameColors.carbon;
    } else if (isLastCalled) {
      bgColor = GameColors.mist.withValues(alpha: 0.55);
      borderColor = GameColors.carbon;
      borderWidth = 1.6;
      textColor = GameColors.carbon;
    } else if (isCalled) {
      bgColor = GameColors.carbon;
      borderColor = GameColors.carbon;
      borderWidth = 1.2;
      textColor = GameColors.paper;
    } else if (number == null) {
      bgColor = GameColors.paper;
      borderColor = GameColors.borderMuted;
      borderWidth = 1.0;
      textColor = GameColors.terrain;
    } else {
      bgColor = GameColors.surfaceWhite;
      borderColor = GameColors.carbon.withValues(alpha: 0.25);
      borderWidth = 1.1;
      textColor = GameColors.carbon;
    }

    return AnimatedScale(
      scale: isSelected ? 0.94 : 1.0,
      duration: const Duration(milliseconds: 140),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('bingo_cell_$cellIndex'),
          borderRadius: BorderRadius.circular(12),
          onTap: canTap ? onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: borderWidth),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: Tween<double>(begin: 0.72, end: 1.0).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: number != null
                      ? Text(
                          '$number',
                          key: ValueKey('cell_num_$number'),
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                            decoration: isCalled && !isInCompletedLine
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                            decorationThickness: 2.2,
                            decorationColor: textColor,
                          ),
                        )
                      : Icon(
                          Icons.add_rounded,
                          key: const ValueKey('cell_empty'),
                          size: 16,
                          color: GameColors.terrain.withValues(alpha: 0.45),
                        ),
                ),
                if (isLastCalled)
                  Positioned(
                    top: 3,
                    right: 4,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: GameColors.carbon,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompletedLinesPainter extends CustomPainter {
  final List<BingoLine> completedLines;

  _CompletedLinesPainter({required this.completedLines});

  @override
  void paint(Canvas canvas, Size size) {
    final cellStep = (size.width + 6) / BingoBoard.gridSize;
    final cellCenterOffset = (cellStep - 6) / 2;

    final paint = Paint()
      ..color = GameColors.carbon.withValues(alpha: 0.32)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final line in completedLines) {
      final firstIndex = line.cellIndices.first;
      final lastIndex = line.cellIndices.last;

      final startRow = firstIndex ~/ BingoBoard.gridSize;
      final startCol = firstIndex % BingoBoard.gridSize;
      final endRow = lastIndex ~/ BingoBoard.gridSize;
      final endCol = lastIndex % BingoBoard.gridSize;

      final start = Offset(
        startCol * cellStep + cellCenterOffset,
        startRow * cellStep + cellCenterOffset,
      );
      final end = Offset(
        endCol * cellStep + cellCenterOffset,
        endRow * cellStep + cellCenterOffset,
      );
      canvas.drawLine(start, end, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CompletedLinesPainter oldDelegate) {
    return oldDelegate.completedLines.length != completedLines.length;
  }
}
