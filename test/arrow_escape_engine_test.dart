import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xweet_games/core/services/storage_service.dart';
import 'package:xweet_games/features/arrow_escape/logic/arrow_collision_engine.dart';
import 'package:xweet_games/features/arrow_escape/logic/arrow_escape_controller.dart';
import 'package:xweet_games/features/arrow_escape/logic/arrow_level_generator.dart';
import 'package:xweet_games/features/arrow_escape/models/arrow_direction.dart';
import 'package:xweet_games/features/arrow_escape/models/arrow_entity.dart';
import 'package:xweet_games/features/arrow_escape/models/arrow_level.dart';
import 'package:xweet_games/features/arrow_escape/models/grid_point.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.init();
  });

  group('ArrowCollisionEngine', () {
    test('detects straight blocking and unblocks when blocker exits', () {
      final blocker = ArrowEntity(
        id: 1,
        cells: const [GridPoint(1, 3), GridPoint(0, 3)],
        direction: ArrowDirection.up,
      );
      final blocked = ArrowEntity(
        id: 2,
        cells: const [GridPoint(1, 0), GridPoint(1, 1)],
        direction: ArrowDirection.right,
      );
      final level = ArrowLevel(
        levelNumber: 1,
        rows: 4,
        cols: 4,
        seed: 1,
        arrows: [blocker, blocked],
        dependencyWaves: 2,
      );

      final occupancy = ArrowCollisionEngine.buildOccupancyGrid(
        level.rows,
        level.cols,
        level.arrows,
      );

      final blockedResult = ArrowCollisionEngine.checkArrowExit(
        blocked,
        occupancy,
        level.rows,
        level.cols,
      );
      expect(blockedResult.isBlocked, isTrue);
      expect(blockedResult.blockerArrowId, equals(1));
      expect(blockedResult.hitPoint, equals(const GridPoint(1, 3)));

      final blockerResult = ArrowCollisionEngine.checkArrowExit(
        blocker,
        occupancy,
        level.rows,
        level.cols,
      );
      expect(blockerResult.isBlocked, isFalse);

      // Remove blocker and verify blocked arrow is now clear.
      final remainingOccupancy = ArrowCollisionEngine.buildOccupancyGrid(
        level.rows,
        level.cols,
        [blocked],
      );
      final unblockedResult = ArrowCollisionEngine.checkArrowExit(
        blocked,
        remainingOccupancy,
        level.rows,
        level.cols,
      );
      expect(unblockedResult.isBlocked, isFalse);
    });

    test('handles multi-bend arrow exit ray correctly without false self-block', () {
      // L-shaped/U-shaped arrow bending around: (2,0) -> (2,1) -> (1,1) -> (1,2) -> (0,2) pointing UP
      final multiBend = ArrowEntity(
        id: 10,
        cells: const [
          GridPoint(2, 0),
          GridPoint(2, 1),
          GridPoint(1, 1),
          GridPoint(1, 2),
          GridPoint(0, 2),
        ],
        direction: ArrowDirection.up,
      );
      expect(multiBend.bendCount, equals(3));

      final level = ArrowLevel(
        levelNumber: 1,
        rows: 4,
        cols: 4,
        seed: 1,
        arrows: [multiBend],
        dependencyWaves: 1,
      );

      final report = ArrowCollisionEngine.analyzeSolvability(level);
      expect(report.isValidGeometry, isTrue);
      expect(report.isSolvable, isTrue);
      expect(report.clearingOrder, equals([10]));
    });

    test('detects deadlock cycle as unsolvable', () {
      // 4 arrows forming a pinwheel deadlock
      final a1 = ArrowEntity(
        id: 1,
        cells: const [GridPoint(0, 0), GridPoint(0, 1)],
        direction: ArrowDirection.right,
      );
      final a2 = ArrowEntity(
        id: 2,
        cells: const [GridPoint(0, 2), GridPoint(1, 2)],
        direction: ArrowDirection.down,
      );
      final a3 = ArrowEntity(
        id: 3,
        cells: const [GridPoint(2, 2), GridPoint(2, 1)],
        direction: ArrowDirection.left,
      );
      final a4 = ArrowEntity(
        id: 4,
        cells: const [GridPoint(2, 0), GridPoint(1, 0)],
        direction: ArrowDirection.up,
      );
      final level = ArrowLevel(
        levelNumber: 1,
        rows: 3,
        cols: 3,
        seed: 0,
        arrows: [a1, a2, a3, a4],
        dependencyWaves: 1,
      );

      final report = ArrowCollisionEngine.analyzeSolvability(level);
      expect(report.isValidGeometry, isTrue);
      expect(report.isSolvable, isFalse);
      expect(ArrowCollisionEngine.suggestHintArrowId(level, const {}), isNull);
    });

    test('suggests unblocked arrow that unlocks blocked neighbors', () {
      // Arrow 1 blocks Arrow 2; Arrow 3 is also free but unblocks nothing.
      final a1 = ArrowEntity(
        id: 1,
        cells: const [GridPoint(1, 2), GridPoint(0, 2)],
        direction: ArrowDirection.up,
      );
      final a2 = ArrowEntity(
        id: 2,
        cells: const [GridPoint(1, 0), GridPoint(1, 1)],
        direction: ArrowDirection.right,
      );
      final a3 = ArrowEntity(
        id: 3,
        cells: const [GridPoint(3, 1), GridPoint(3, 0)],
        direction: ArrowDirection.left,
      );
      final level = ArrowLevel(
        levelNumber: 1,
        rows: 4,
        cols: 4,
        seed: 0,
        arrows: [a1, a2, a3],
        dependencyWaves: 2,
      );

      expect(
        ArrowCollisionEngine.suggestHintArrowId(level, const {}),
        equals(1),
      );
    });
  });

  group('ArrowLevelGenerator Procedural Solvability & Progression', () {
    test('generates 50 consecutive levels with guaranteed solvability and valid geometry', () {
      for (int lvl = 1; lvl <= 50; lvl++) {
        final level = ArrowLevelGenerator.generateLevel(lvl);
        final report = ArrowCollisionEngine.analyzeSolvability(level);

        expect(
          report.isValidGeometry,
          isTrue,
          reason: 'Level $lvl failed geometry: ${report.failureReason}',
        );
        expect(
          report.isSolvable,
          isTrue,
          reason: 'Level $lvl was unsolvable: ${report.failureReason}',
        );
        expect(level.arrows.length, greaterThanOrEqualTo(3));
        expect(level.fillRatio, greaterThan(0.55));
      }
    });

    test('gradually increases grid size and multi-bend complexity across levels', () {
      final lvl1 = ArrowLevelGenerator.generateLevel(1);
      final lvl4 = ArrowLevelGenerator.generateLevel(4);
      final lvl10 = ArrowLevelGenerator.generateLevel(10);
      final lvl20 = ArrowLevelGenerator.generateLevel(20);
      final lvl35 = ArrowLevelGenerator.generateLevel(35);
      final lvl45 = ArrowLevelGenerator.generateLevel(45);

      expect(lvl1.rows, equals(4));
      expect(lvl4.rows, equals(5));
      expect(lvl10.rows, equals(7));
      expect(lvl20.rows, equals(10));
      expect(lvl20.cols, equals(9));
      expect(lvl35.rows, equals(13));
      expect(lvl35.cols, equals(11));
      expect(lvl45.rows, equals(14));
      expect(lvl45.cols, equals(12));

      int totalBends(ArrowLevel level) =>
          level.arrows.fold(0, (sum, a) => sum + a.bendCount);

      expect(totalBends(lvl45), greaterThan(totalBends(lvl1)));
      expect(lvl45.arrows.length, greaterThan(lvl1.arrows.length));
      expect(lvl45.arrows.length, greaterThanOrEqualTo(20));
    });

    test('level generation is deterministic for the same level number', () {
      final a = ArrowLevelGenerator.generateLevel(14);
      final b = ArrowLevelGenerator.generateLevel(14);

      expect(a.rows, equals(b.rows));
      expect(a.cols, equals(b.cols));
      expect(a.arrows.length, equals(b.arrows.length));
      for (int i = 0; i < a.arrows.length; i++) {
        expect(a.arrows[i].cells, equals(b.arrows[i].cells));
        expect(a.arrows[i].direction, equals(b.arrows[i].direction));
      }
    });
  });

  group('ArrowEscapeController & Local Persistence', () {
    test('solves a full generated level via hints and persists unlocked level', () async {
      final controller = ArrowEscapeController(persistProgress: true);
      controller.init(initialLevelNumber: 1);

      expect(controller.state!.level.levelNumber, equals(1));
      expect(controller.state!.isCompleted, isFalse);

      int safety = 0;
      while (!controller.state!.isCompleted && safety < 100) {
        final hintId = controller.requestHint();
        expect(hintId, isNotNull);
        final outcome = controller.tapArrow(hintId!);
        expect(outcome.type, equals(ArrowTapResultType.exited));
        safety++;
      }

      await controller.pendingPersistence;
      expect(controller.state!.isCompleted, isTrue);
      expect(StorageService.instance.arrowEscapeCurrentLevel, equals(2));
      expect(StorageService.instance.arrowEscapeHighestLevel, equals(2));
      expect(StorageService.instance.arrowEscapeLevelsCompleted, equals(1));
    });

    test('saves and restores partial mid-level progress across restarts', () async {
      final controller1 = ArrowEscapeController(persistProgress: true);
      controller1.init(initialLevelNumber: 2);
      final hintId = controller1.requestHint()!;
      final res = controller1.tapArrow(hintId);
      expect(res.type, equals(ArrowTapResultType.exited));
      await controller1.pendingPersistence;

      // Simulate reopening the app with a fresh controller.
      final controller2 = ArrowEscapeController(persistProgress: true);
      controller2.init();
      expect(controller2.state!.level.levelNumber, equals(2));
      expect(controller2.state!.clearedArrowIds, contains(hintId));
      expect(controller2.state!.moves, equals(1));

      controller2.restartLevel();
      await controller2.pendingPersistence;
      expect(controller2.state!.clearedArrowIds, isEmpty);
      expect(controller2.state!.moves, equals(0));
      expect(controller2.state!.lives, equals(4));
    });

    test('deducts lives on blocked taps and fails after 4 mistakes until restarted', () async {
      final controller = ArrowEscapeController(persistProgress: true);
      controller.init(
        customLevel: ArrowLevel(
          levelNumber: 1,
          rows: 4,
          cols: 4,
          seed: 1,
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
        ),
      );

      expect(controller.state!.lives, equals(4));
      for (int i = 3; i >= 1; i--) {
        final blocked = controller.tapArrow(2);
        expect(blocked.type, equals(ArrowTapResultType.blocked));
        expect(blocked.remainingLives, equals(i));
        expect(blocked.outOfLives, isFalse);
        expect(controller.state!.isFailed, isFalse);
      }

      // 4th mistake triggers out of lives
      final fatal = controller.tapArrow(2);
      expect(fatal.type, equals(ArrowTapResultType.blocked));
      expect(fatal.remainingLives, equals(0));
      expect(fatal.outOfLives, isTrue);
      expect(controller.state!.isFailed, isTrue);

      // Subsequent taps are ignored while failed
      final ignored = controller.tapArrow(1);
      expect(ignored.type, equals(ArrowTapResultType.empty));

      // Restart restores 4 lives
      controller.restartLevel();
      expect(controller.state!.lives, equals(4));
      expect(controller.state!.isFailed, isFalse);
    });
  });
}
