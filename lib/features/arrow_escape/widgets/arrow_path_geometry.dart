import 'dart:math' as math;
import 'dart:ui';

import '../models/arrow_direction.dart';
import '../models/arrow_entity.dart';

/// Pure geometry utilities for converting grid-based arrows into smooth
/// rounded-corner vector paths and slicing them along their exit trajectory.
class ArrowPathGeometry {
  const ArrowPathGeometry._();

  /// Computes the pixel center of grid cell `(row, col)`.
  static Offset cellCenter(
    int row,
    int col,
    double cellSize,
    Offset origin,
  ) {
    return Offset(
      origin.dx + (col + 0.5) * cellSize,
      origin.dy + (row + 0.5) * cellSize,
    );
  }

  /// Builds the resting spine points (in pixels) for [arrow], trimmed slightly
  /// at the tail and head so tightly packed arrows keep crisp whitespace gaps.
  static List<Offset> buildRestSpine({
    required ArrowEntity arrow,
    required double cellSize,
    required Offset origin,
  }) {
    final raw = <Offset>[
      for (final c in arrow.cells) cellCenter(c.row, c.col, cellSize, origin),
    ];

    if (raw.length < 2) return raw;

    final trim = cellSize * 0.16;

    // Trim tail slightly along first segment.
    final tailVec = raw[1] - raw[0];
    final tailLen = tailVec.distance;
    if (tailLen > trim * 1.5) {
      raw[0] = raw[0] + (tailVec / tailLen) * trim;
    }

    // Trim head slightly back along last segment so arrowhead tip sits comfortably inside cell.
    final lastIdx = raw.length - 1;
    final headVec = raw[lastIdx] - raw[lastIdx - 1];
    final headLen = headVec.distance;
    if (headLen > trim * 1.5) {
      raw[lastIdx] = raw[lastIdx] - (headVec / headLen) * (trim * 0.65);
    }

    return raw;
  }

  /// Extracts a sliding window of length `bodyLength` along the extended exit
  /// trajectory `[...restSpine, exitFarPoint]` for animation [progress] in `[0, 1]`.
  static List<Offset> computeSlidingSpine({
    required ArrowEntity arrow,
    required double cellSize,
    required Offset origin,
    required double progress,
    required double boardExtent,
  }) {
    final rest = buildRestSpine(
      arrow: arrow,
      cellSize: cellSize,
      origin: origin,
    );
    if (progress <= 0.0) return rest;

    final bodyLength = _polylineLength(rest);
    final dirOffset = Offset(
      arrow.direction.dc.toDouble(),
      arrow.direction.dr.toDouble(),
    );
    final exitMargin = boardExtent + cellSize * 1.6;
    final extended = <Offset>[
      ...rest,
      rest.last + dirOffset * exitMargin,
    ];

    final travelDistance = bodyLength + boardExtent + cellSize * 1.1;
    final startDist = progress.clamp(0.0, 1.0) * travelDistance;
    final endDist = startDist + bodyLength;

    return _slicePolyline(extended, startDist, endDist);
  }

  /// Builds a rounded-corner [Path] from [points] using quadratic Bézier fillets
  /// at every bend.
  static Path buildRoundedPath(List<Offset> points, double cornerRadius) {
    final path = Path();
    if (points.isEmpty) return path;
    if (points.length == 1) {
      path.moveTo(points.first.dx, points.first.dy);
      return path;
    }

    path.moveTo(points.first.dx, points.first.dy);
    if (points.length == 2 || cornerRadius <= 0) {
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      return path;
    }

    for (int i = 1; i < points.length - 1; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      final next = points[i + 1];

      final v1 = curr - prev;
      final v2 = next - curr;
      final len1 = v1.distance;
      final len2 = v2.distance;

      if (len1 < 0.001 || len2 < 0.001) {
        path.lineTo(curr.dx, curr.dy);
        continue;
      }

      final u1 = v1 / len1;
      final u2 = v2 / len2;

      // Collinear check: skip fillet if straight.
      final dot = u1.dx * u2.dx + u1.dy * u2.dy;
      if (dot > 0.999) {
        path.lineTo(curr.dx, curr.dy);
        continue;
      }

      final r = math.min(cornerRadius, math.min(len1, len2) * 0.48);
      final pBefore = curr - u1 * r;
      final pAfter = curr + u2 * r;

      path.lineTo(pBefore.dx, pBefore.dy);
      path.quadraticBezierTo(curr.dx, curr.dy, pAfter.dx, pAfter.dy);
    }

    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  /// Builds a crisp open-chevron arrowhead path centered with apex at [tip]
  /// facing [direction].
  static Path buildArrowheadPath({
    required Offset tip,
    required ArrowDirection direction,
    required double cellSize,
  }) {
    final armLength = cellSize * 0.25;
    final wingSpread = cellSize * 0.20;

    final forward = Offset(direction.dc.toDouble(), direction.dr.toDouble());
    final perp = Offset(-forward.dy, forward.dx);

    final leftWing = tip - forward * armLength + perp * wingSpread;
    final rightWing = tip - forward * armLength - perp * wingSpread;

    return Path()
      ..moveTo(leftWing.dx, leftWing.dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(rightWing.dx, rightWing.dy);
  }

  static double _polylineLength(List<Offset> points) {
    double total = 0;
    for (int i = 1; i < points.length; i++) {
      total += (points[i] - points[i - 1]).distance;
    }
    return total;
  }

  static List<Offset> _slicePolyline(
    List<Offset> points,
    double startDist,
    double endDist,
  ) {
    if (points.length < 2) return points;

    final result = <Offset>[];
    double accumulated = 0;
    bool started = false;

    for (int i = 0; i < points.length - 1; i++) {
      final a = points[i];
      final b = points[i + 1];
      final segLen = (b - a).distance;
      if (segLen < 0.0001) continue;

      final segStart = accumulated;
      final segEnd = accumulated + segLen;

      if (!started && endDist >= segStart && startDist <= segEnd) {
        final tStart = ((startDist - segStart) / segLen).clamp(0.0, 1.0);
        final pStart = Offset.lerp(a, b, tStart)!;
        result.add(pStart);
        started = true;
      }

      if (started) {
        if (endDist <= segEnd) {
          final tEnd = ((endDist - segStart) / segLen).clamp(0.0, 1.0);
          final pEnd = Offset.lerp(a, b, tEnd)!;
          if ((pEnd - result.last).distance > 0.001) {
            result.add(pEnd);
          }
          break;
        } else {
          if ((b - result.last).distance > 0.001) {
            result.add(b);
          }
        }
      }

      accumulated = segEnd;
    }

    if (result.length < 2) {
      return [points[points.length - 2], points.last];
    }
    return result;
  }
}
