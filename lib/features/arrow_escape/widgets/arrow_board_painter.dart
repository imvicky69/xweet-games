import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:xweet_games/core/constants/game_colors.dart';

import '../models/arrow_entity.dart';
import '../models/arrow_level.dart';
import 'arrow_path_geometry.dart';

/// Snapshot of an arrow currently sliding off the board.
class ExitingArrowRenderState {
  final ArrowEntity arrow;
  final double progress;

  const ExitingArrowRenderState({
    required this.arrow,
    required this.progress,
  });
}

/// CustomPainter rendering the editorial grid dots, rounded straight/multi-bend
/// arrows, hint glow, blocked shake feedback, and sliding exit animations.
class ArrowBoardPainter extends CustomPainter {
  final ArrowLevel level;
  final List<ArrowEntity> activeArrows;
  final List<ExitingArrowRenderState> exitingArrows;
  final int? hintedArrowId;
  final double hintPulse;
  final int? shakingArrowId;
  final Offset shakeOffset;
  final double shakeFlash;
  final double completionPulse;

  const ArrowBoardPainter({
    required this.level,
    required this.activeArrows,
    required this.exitingArrows,
    required this.hintedArrowId,
    required this.hintPulse,
    required this.shakingArrowId,
    required this.shakeOffset,
    required this.shakeFlash,
    required this.completionPulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = math.min(
      size.width / level.cols,
      size.height / level.rows,
    );
    final boardWidth = cellSize * level.cols;
    final boardHeight = cellSize * level.rows;
    final origin = Offset(
      (size.width - boardWidth) / 2,
      (size.height - boardHeight) / 2,
    );
    final boardExtent = math.max(boardWidth, boardHeight);

    _paintGridDots(canvas, cellSize, origin);

    final strokeWidth = (cellSize * 0.16).clamp(3.2, 8.2);
    final cornerRadius = cellSize * 0.28;

    // 1. Paint stationary / shaking / hinted active arrows.
    for (final arrow in activeArrows) {
      final isHinted = arrow.id == hintedArrowId;
      final isShaking = arrow.id == shakingArrowId;

      final spine = ArrowPathGeometry.buildRestSpine(
        arrow: arrow,
        cellSize: cellSize,
        origin: origin,
      );

      final offset = isShaking ? shakeOffset : Offset.zero;
      final shiftedSpine = offset == Offset.zero
          ? spine
          : spine.map((p) => p + offset).toList(growable: false);

      final path = ArrowPathGeometry.buildRoundedPath(
        shiftedSpine,
        cornerRadius,
      );
      final headPath = ArrowPathGeometry.buildArrowheadPath(
        tip: shiftedSpine.last,
        direction: arrow.direction,
        cellSize: cellSize,
      );

      if (isHinted) {
        final haloPaint = Paint()
          ..color = GameColors.signalLime.withValues(
            alpha: 0.45 + 0.45 * hintPulse,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth * 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(path, haloPaint);
        canvas.drawPath(headPath, haloPaint);
      }

      final inkColor = isShaking
          ? Color.lerp(GameColors.carbon, GameColors.error, shakeFlash)!
          : GameColors.carbon;

      final arrowPaint = Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(path, arrowPaint);
      canvas.drawPath(headPath, arrowPaint);
    }

    // 2. Paint exiting arrows gliding along their path and off the board.
    for (final exiting in exitingArrows) {
      final slidingSpine = ArrowPathGeometry.computeSlidingSpine(
        arrow: exiting.arrow,
        cellSize: cellSize,
        origin: origin,
        progress: exiting.progress,
        boardExtent: boardExtent,
      );

      final fadeAlpha = exiting.progress < 0.72
          ? 1.0
          : (1.0 - ((exiting.progress - 0.72) / 0.28)).clamp(0.0, 1.0);

      final path = ArrowPathGeometry.buildRoundedPath(
        slidingSpine,
        cornerRadius,
      );
      final headPath = ArrowPathGeometry.buildArrowheadPath(
        tip: slidingSpine.last,
        direction: exiting.arrow.direction,
        cellSize: cellSize,
      );

      final exitPaint = Paint()
        ..color = GameColors.carbon.withValues(alpha: fadeAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(path, exitPaint);
      canvas.drawPath(headPath, exitPaint);
    }

    // 3. Paint subtle board completion celebration ring when cleared.
    if (completionPulse > 0.0 && completionPulse < 1.0) {
      final center = Offset(size.width / 2, size.height / 2);
      final maxRadius = boardExtent * 0.55;
      final radius = maxRadius * Curves.easeOut.transform(completionPulse);
      final alpha = (1.0 - completionPulse).clamp(0.0, 1.0) * 0.55;

      final ringPaint = Paint()
        ..color = GameColors.signalLime.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0;
      canvas.drawCircle(center, radius, ringPaint);
    }
  }

  void _paintGridDots(Canvas canvas, double cellSize, Offset origin) {
    final dotPaint = Paint()
      ..color = GameColors.terrain.withValues(alpha: 0.26)
      ..style = PaintingStyle.fill;
    final dotRadius = (cellSize * 0.042).clamp(1.2, 2.5);

    for (int r = 0; r < level.rows; r++) {
      for (int c = 0; c < level.cols; c++) {
        final center = ArrowPathGeometry.cellCenter(r, c, cellSize, origin);
        canvas.drawCircle(center, dotRadius, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant ArrowBoardPainter oldDelegate) {
    return oldDelegate.level != level ||
        oldDelegate.activeArrows != activeArrows ||
        oldDelegate.exitingArrows != exitingArrows ||
        oldDelegate.hintedArrowId != hintedArrowId ||
        oldDelegate.hintPulse != hintPulse ||
        oldDelegate.shakingArrowId != shakingArrowId ||
        oldDelegate.shakeOffset != shakeOffset ||
        oldDelegate.shakeFlash != shakeFlash ||
        oldDelegate.completionPulse != completionPulse;
  }
}
