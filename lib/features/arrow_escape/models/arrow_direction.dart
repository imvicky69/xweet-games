import 'dart:math' as math;

/// Cardinal direction in which an arrow points and exits the board.
enum ArrowDirection {
  up(-1, 0),
  right(0, 1),
  down(1, 0),
  left(0, -1);

  final int dr;
  final int dc;

  const ArrowDirection(this.dr, this.dc);

  /// Angle in radians where 0 points right (+X), clockwise positive (Flutter canvas).
  double get angleRadians {
    switch (this) {
      case ArrowDirection.right:
        return 0;
      case ArrowDirection.down:
        return math.pi / 2;
      case ArrowDirection.left:
        return math.pi;
      case ArrowDirection.up:
        return -math.pi / 2;
    }
  }

  ArrowDirection get opposite {
    switch (this) {
      case ArrowDirection.up:
        return ArrowDirection.down;
      case ArrowDirection.right:
        return ArrowDirection.left;
      case ArrowDirection.down:
        return ArrowDirection.up;
      case ArrowDirection.left:
        return ArrowDirection.right;
    }
  }

  static ArrowDirection? fromDelta(int dr, int dc) {
    if (dr == -1 && dc == 0) return ArrowDirection.up;
    if (dr == 0 && dc == 1) return ArrowDirection.right;
    if (dr == 1 && dc == 0) return ArrowDirection.down;
    if (dr == 0 && dc == -1) return ArrowDirection.left;
    return null;
  }
}
