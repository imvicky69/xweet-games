import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xweet_games/core/services/storage_service.dart';
import 'package:xweet_games/core/theme/game_theme.dart';
import 'package:xweet_games/features/arrow_escape/logic/arrow_escape_controller.dart';
import 'package:xweet_games/features/arrow_escape/models/arrow_direction.dart';
import 'package:xweet_games/features/arrow_escape/models/arrow_entity.dart';
import 'package:xweet_games/features/arrow_escape/models/arrow_level.dart';
import 'package:xweet_games/features/arrow_escape/models/grid_point.dart';
import 'package:xweet_games/features/arrow_escape/screens/arrow_escape_screen.dart';
import 'package:xweet_games/features/arrow_escape/widgets/arrow_path_geometry.dart';
import 'package:xweet_games/features/hub/screens/game_hub_screen.dart';
import 'package:xweet_games/main.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.init();
  });

  /// Builds a deterministic 4x4 puzzle where:
  /// - Arrow 1 (id=1): (1,2) -> (0,2) pointing UP (unblocked)
  /// - Arrow 2 (id=2): (1,0) -> (1,1) pointing RIGHT (blocked by Arrow 1 at (1,2))
  ArrowLevel buildTwoArrowLevel() {
    return ArrowLevel(
      levelNumber: 1,
      rows: 4,
      cols: 4,
      seed: 42,
      arrows: [
        ArrowEntity(
          id: 1,
          cells: const [GridPoint(1, 2), GridPoint(0, 2)],
          direction: ArrowDirection.up,
        ),
        ArrowEntity(
          id: 2,
          cells: const [GridPoint(1, 0), GridPoint(1, 1)],
          direction: ArrowDirection.right,
        ),
      ],
      dependencyWaves: 2,
    );
  }

  Future<void> tapGridCell(
    WidgetTester tester,
    ArrowLevel level,
    GridPoint cell,
  ) async {
    final gestureFinder = find.byKey(
      const ValueKey('arrow_escape_board_gesture'),
    );
    final rect = tester.getRect(gestureFinder);
    const innerPadding = 12.0;
    final drawWidth = rect.width - innerPadding * 2;
    final drawHeight = rect.height - innerPadding * 2;
    final cellSize = math.min(drawWidth / level.cols, drawHeight / level.rows);
    final origin = Offset(
      rect.left + innerPadding + (drawWidth - cellSize * level.cols) / 2,
      rect.top + innerPadding + (drawHeight - cellSize * level.rows) / 2,
    );
    final target = ArrowPathGeometry.cellCenter(
      cell.row,
      cell.col,
      cellSize,
      origin,
    );
    await tester.tapAt(target);
  }

  testWidgets('Touch interactions: blocked arrow shakes, unblocked arrow slides out, level completes', (
    WidgetTester tester,
  ) async {
    final level = buildTwoArrowLevel();
    final controller = ArrowEscapeController(persistProgress: true)
      ..init(customLevel: level);

    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: ArrowEscapeScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LVL 01'), findsOneWidget);
    expect(find.text('2 left'), findsOneWidget);
    expect(find.byKey(const ValueKey('arrow_heart_0_true')), findsOneWidget);
    expect(find.byKey(const ValueKey('arrow_heart_3_true')), findsOneWidget);

    // 1. Tap blocked Arrow 2 at (1, 0) -> loses 1 life, stays blocked.
    await tapGridCell(tester, level, const GridPoint(1, 0));
    await tester.pump(const Duration(milliseconds: 50));
    expect(controller.state!.clearedArrowIds, isEmpty);
    expect(controller.state!.moves, equals(0));
    expect(controller.state!.lives, equals(3));
    expect(find.text('2 left'), findsOneWidget);
    expect(find.byKey(const ValueKey('arrow_heart_3_false')), findsOneWidget);

    // Let shake animation finish cleanly.
    await tester.pump(const Duration(milliseconds: 350));

    // 2. Tap Hint button -> highlights Arrow 1 (the only unblocked arrow).
    await tester.tap(find.byKey(const ValueKey('arrow_hint_button')));
    await tester.pump();
    expect(controller.state!.hintedArrowId, equals(1));

    // 3. Tap unblocked Arrow 1 at (0, 2) -> clears Arrow 1 and unblocks Arrow 2.
    await tapGridCell(tester, level, const GridPoint(0, 2));
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.state!.clearedArrowIds, contains(1));
    expect(controller.state!.moves, equals(1));
    expect(find.text('1 left'), findsOneWidget);

    // Finish exit animation.
    await tester.pump(const Duration(milliseconds: 400));

    // 4. Tap Restart -> restores both arrows and all 4 lives.
    await tester.tap(find.byKey(const ValueKey('arrow_restart_button')));
    await tester.pumpAndSettle();
    expect(controller.state!.clearedArrowIds, isEmpty);
    expect(controller.state!.moves, equals(0));
    expect(controller.state!.lives, equals(4));
    expect(find.text('2 left'), findsOneWidget);

    // 5. Solve full board via touch taps: Arrow 1 then Arrow 2.
    await tapGridCell(tester, level, const GridPoint(0, 2));
    await tester.pump(const Duration(milliseconds: 450));
    await tapGridCell(tester, level, const GridPoint(1, 1));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(controller.state!.isCompleted, isTrue);
    expect(find.text('Level 1 Cleared'), findsOneWidget);

    await controller.pendingPersistence;
    expect(StorageService.instance.arrowEscapeCurrentLevel, equals(2));

    // 6. Tap Next Level CTA -> loads Level 2.
    await tester.tap(find.byKey(const ValueKey('arrow_next_level_button')));
    await tester.pumpAndSettle();
    expect(find.text('LVL 02'), findsOneWidget);
    expect(find.text('Level 1 Cleared'), findsNothing);
  });

  testWidgets('4 blocked taps trigger Out of Lives overlay and Restart restores 4 hearts', (
    WidgetTester tester,
  ) async {
    final level = buildTwoArrowLevel();
    final controller = ArrowEscapeController(persistProgress: false)
      ..init(customLevel: level);

    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: ArrowEscapeScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    for (int i = 0; i < 4; i++) {
      await tapGridCell(tester, level, const GridPoint(1, 0));
      await tester.pump(const Duration(milliseconds: 350));
    }
    await tester.pumpAndSettle();

    expect(controller.state!.isFailed, isTrue);
    expect(find.text('Out of Lives'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('arrow_out_of_lives_restart_button')),
    );
    await tester.pumpAndSettle();

    expect(controller.state!.lives, equals(4));
    expect(controller.state!.isFailed, isFalse);
    expect(find.text('Out of Lives'), findsNothing);
    expect(find.byKey(const ValueKey('arrow_heart_3_true')), findsOneWidget);
  });

  testWidgets('High-level 12x14 board renders cleanly on compact mobile viewport without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ArrowEscapeController(persistProgress: false)
      ..init(initialLevelNumber: 45);

    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: ArrowEscapeScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LVL 45'), findsOneWidget);
    final boardSize = tester.getSize(
      find.byKey(const ValueKey('arrow_escape_board_gesture')),
    );
    expect(boardSize.width, greaterThan(280));
    expect(boardSize.height, greaterThan(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('GameHubScreen displays Arrow Escape and navigates to ArrowEscapeScreen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const XweetGamesApp());
    await tester.pumpAndSettle();

    expect(find.byType(GameHubScreen), findsOneWidget);
    expect(find.text('5 GAMES'), findsOneWidget);

    final playBtn = find.text('PLAY ARROW ESCAPE');
    await tester.scrollUntilVisible(playBtn, 250);
    await tester.pumpAndSettle();

    await tester.tap(playBtn);
    await tester.pumpAndSettle();

    expect(find.byType(ArrowEscapeScreen), findsOneWidget);
    expect(find.text('LVL 01'), findsOneWidget);
  });
}
