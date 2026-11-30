import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:xweet_games/core/constants/game_colors.dart';
import 'package:xweet_games/core/services/audio_service.dart';

import '../logic/arrow_escape_controller.dart';
import '../models/arrow_direction.dart';
import '../models/arrow_entity.dart';
import '../models/grid_point.dart';
import 'arrow_board_painter.dart';
import 'arrow_path_geometry.dart';

class _ExitingArrowAnim {
  final ArrowEntity arrow;
  final AnimationController controller;

  _ExitingArrowAnim({
    required this.arrow,
    required this.controller,
  });
}

/// Interactive puzzle board handling touch hit-testing, smooth path-sliding
/// exit animations, blocked shake + haptic feedback, and completion pulse.
class ArrowBoardWidget extends StatefulWidget {
  final ArrowEscapeController controller;
  final VoidCallback? onBoardCleared;

  const ArrowBoardWidget({
    super.key,
    required this.controller,
    this.onBoardCleared,
  });

  @override
  State<ArrowBoardWidget> createState() => _ArrowBoardWidgetState();
}

class _ArrowBoardWidgetState extends State<ArrowBoardWidget>
    with TickerProviderStateMixin {
  final Map<int, _ExitingArrowAnim> _exitingAnims = {};

  late final AnimationController _shakeController;
  int? _shakingArrowId;
  ArrowDirection _shakeDirection = ArrowDirection.right;

  late final AnimationController _hintPulseController;
  late final AnimationController _completionPulseController;

  int? _lastLevelNumber;
  bool _wasCompleted = false;

  @override
  void initState() {
    super.initState();

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..addListener(() {
        if (mounted) setState(() {});
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _shakingArrowId = null;
          });
        }
      });

    _hintPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..addListener(() {
        if (mounted) setState(() {});
      });

    _completionPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    )..addListener(() {
        if (mounted) setState(() {});
      });

    widget.controller.addListener(_handleControllerChange);
    _syncHintAnimation();
  }

  @override
  void didUpdateWidget(covariant ArrowBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChange);
      widget.controller.addListener(_handleControllerChange);
      _clearExitingAnimations();
      _syncHintAnimation();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChange);
    _clearExitingAnimations();
    _shakeController.dispose();
    _hintPulseController.dispose();
    _completionPulseController.dispose();
    super.dispose();
  }

  void _clearExitingAnimations() {
    for (final anim in _exitingAnims.values) {
      anim.controller.dispose();
    }
    _exitingAnims.clear();
  }

  void _handleControllerChange() {
    final state = widget.controller.state;
    if (state == null) return;

    if (_lastLevelNumber != state.level.levelNumber ||
        (state.clearedArrowIds.isEmpty && state.moves == 0)) {
      _lastLevelNumber = state.level.levelNumber;
      _wasCompleted = state.isCompleted;
      _clearExitingAnimations();
      _shakingArrowId = null;
      _completionPulseController.reset();
    }

    _syncHintAnimation();

    if (state.isCompleted && !_wasCompleted) {
      _wasCompleted = true;
      _completionPulseController.forward(from: 0.0);
    }
  }

  void _syncHintAnimation() {
    final hasHint = widget.controller.state?.hintedArrowId != null;
    if (hasHint) {
      if (!_hintPulseController.isAnimating) {
        _hintPulseController.repeat(reverse: true);
      }
    } else {
      if (_hintPulseController.isAnimating) {
        _hintPulseController.stop();
        _hintPulseController.reset();
      }
    }
  }

  void _handleTapDown(TapDownDetails details, Size boardSize) {
    final state = widget.controller.state;
    if (state == null || state.isCompleted) return;

    final level = state.level;
    final cellSize = math.min(
      boardSize.width / level.cols,
      boardSize.height / level.rows,
    );
    final boardWidth = cellSize * level.cols;
    final boardHeight = cellSize * level.rows;
    final origin = Offset(
      (boardSize.width - boardWidth) / 2,
      (boardSize.height - boardHeight) / 2,
    );

    final tappedArrow = _hitTestArrow(
      localPosition: details.localPosition,
      origin: origin,
      cellSize: cellSize,
      rows: level.rows,
      cols: level.cols,
      activeArrows: state.activeArrows,
    );
    if (tappedArrow == null) return;

    final outcome = widget.controller.tapArrow(tappedArrow.id);
    if (outcome.type == ArrowTapResultType.exited && outcome.arrow != null) {
      AudioService.instance.triggerHaptic();
      AudioService.instance.playTapSound();
      _startExitAnimation(outcome.arrow!, outcome.levelCompleted);
    } else if (outcome.type == ArrowTapResultType.blocked &&
        outcome.arrow != null) {
      AudioService.instance.triggerHeavyHaptic();
      _startBlockedShake(outcome.arrow!);
    }
  }

  ArrowEntity? _hitTestArrow({
    required Offset localPosition,
    required Offset origin,
    required double cellSize,
    required int rows,
    required int cols,
    required List<ArrowEntity> activeArrows,
  }) {
    final col = ((localPosition.dx - origin.dx) / cellSize).floor();
    final row = ((localPosition.dy - origin.dy) / cellSize).floor();

    if (row >= 0 && row < rows && col >= 0 && col < cols) {
      final point = GridPoint(row, col);
      for (final arrow in activeArrows) {
        if (arrow.occupies(point)) {
          return arrow;
        }
      }
    }

    // Fallback forgiving touch: nearest cell center within 0.55 cell radius.
    ArrowEntity? closest;
    double bestDist = cellSize * 0.55;
    for (final arrow in activeArrows) {
      for (final cell in arrow.cells) {
        final center = ArrowPathGeometry.cellCenter(
          cell.row,
          cell.col,
          cellSize,
          origin,
        );
        final dist = (localPosition - center).distance;
        if (dist < bestDist) {
          bestDist = dist;
          closest = arrow;
        }
      }
    }
    return closest;
  }

  void _startExitAnimation(ArrowEntity arrow, bool isFinalArrow) {
    _exitingAnims[arrow.id]?.controller.dispose();

    final durationMs = (240 + arrow.length * 16).clamp(260, 380);
    final animController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: durationMs),
    );

    animController.addListener(() {
      if (mounted) setState(() {});
    });

    animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        final entry = _exitingAnims.remove(arrow.id);
        entry?.controller.dispose();
        if (mounted) {
          setState(() {});
          if (isFinalArrow && _exitingAnims.isEmpty) {
            widget.onBoardCleared?.call();
          }
        }
      }
    });

    _exitingAnims[arrow.id] = _ExitingArrowAnim(
      arrow: arrow,
      controller: animController,
    );
    animController.forward();
  }

  void _startBlockedShake(ArrowEntity arrow) {
    setState(() {
      _shakingArrowId = arrow.id;
      _shakeDirection = arrow.direction;
    });
    _shakeController.forward(from: 0.0);
  }

  Offset _computeShakeOffset(double cellSize) {
    if (_shakingArrowId == null || !_shakeController.isAnimating) {
      return Offset.zero;
    }
    final t = _shakeController.value;
    final damp = 1.0 - t;
    final amplitude = (cellSize * 0.13).clamp(4.0, 8.0);
    final wave = math.sin(t * math.pi * 5.0) * damp * amplitude;

    // Shake along perpendicular + slight forward nudge feel, or horizontal/axial.
    return Offset(
      _shakeDirection.dc != 0 ? wave : wave * 0.85,
      _shakeDirection.dr != 0 ? wave : 0.0,
    );
  }

  double _canvasScaleForCols(int cols) {
    if (cols <= 4) return 0.72;
    if (cols == 5) return 0.80;
    if (cols == 6) return 0.87;
    if (cols == 7) return 0.93;
    if (cols == 8) return 0.97;
    return 1.0;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        if (state == null) {
          return const SizedBox.shrink();
        }

        final level = state.level;
        final canvasScale = _canvasScaleForCols(level.cols);
        final exitingList = _exitingAnims.values
            .map(
              (entry) => ExitingArrowRenderState(
                arrow: entry.arrow,
                progress: Curves.easeInCubic.transform(entry.controller.value),
              ),
            )
            .toList(growable: false);

        return Center(
          child: FractionallySizedBox(
            widthFactor: canvasScale,
            heightFactor: canvasScale,
            child: Center(
              child: AspectRatio(
                aspectRatio: level.cols / level.rows,
                child: Container(
                  decoration: BoxDecoration(
                    color: GameColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: GameColors.carbon,
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: GameColors.carbon.withValues(alpha: 0.06),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22.5),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final innerPadding =
                            level.cols >= 10 ? 8.0 : 12.0;
                        final drawWidth =
                            (constraints.maxWidth - innerPadding * 2)
                                .clamp(40.0, 2000.0);
                        final drawHeight =
                            (constraints.maxHeight - innerPadding * 2)
                                .clamp(40.0, 2000.0);
                        final drawSize = Size(drawWidth, drawHeight);
                        final cellSize = math.min(
                          drawSize.width / level.cols,
                          drawSize.height / level.rows,
                        );
                        final shakeOffset = _computeShakeOffset(cellSize);
                        final shakeFlash = _shakingArrowId != null &&
                                _shakeController.isAnimating
                            ? (1.0 - _shakeController.value).clamp(0.0, 1.0)
                            : 0.0;

                        return GestureDetector(
                          key: const ValueKey('arrow_escape_board_gesture'),
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (details) {
                            final adjusted = TapDownDetails(
                              globalPosition: details.globalPosition,
                              localPosition: details.localPosition -
                                  Offset(innerPadding, innerPadding),
                              kind: details.kind,
                            );
                            _handleTapDown(adjusted, drawSize);
                          },
                          child: Padding(
                            padding: EdgeInsets.all(innerPadding),
                            child: CustomPaint(
                              size: drawSize,
                              painter: ArrowBoardPainter(
                                level: level,
                                activeArrows: state.activeArrows,
                                exitingArrows: exitingList,
                                hintedArrowId: state.hintedArrowId,
                                hintPulse: _hintPulseController.value,
                                shakingArrowId: _shakingArrowId,
                                shakeOffset: shakeOffset,
                                shakeFlash: shakeFlash,
                                completionPulse:
                                    _completionPulseController.value,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
