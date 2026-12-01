import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xweet_games/core/services/app_config_service.dart';
import 'package:xweet_games/core/services/storage_service.dart';
import 'package:xweet_games/core/theme/game_theme.dart';
import 'package:xweet_games/features/hub/screens/game_hub_screen.dart';
import 'package:xweet_games/features/settings/screens/settings_screen.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Xweet Games',
      packageName: 'in.xweet.games',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await StorageService.instance.init();
    AppConfigService.instance.debugFetcher = null;
    AppConfigService.instance.debugTodayProvider = null;
    AppConfigService.instance.debugBuildNumberProvider = null;
  });

  tearDown(() {
    AppConfigService.instance.debugFetcher = null;
    AppConfigService.instance.debugTodayProvider = null;
    AppConfigService.instance.debugBuildNumberProvider = null;
  });

  String sampleConfigJson({
    String latestVersion = '1.1.0',
    int latestBuild = 2,
    int minimumBuild = 1,
    bool announcementEnabled = false,
    String announcementMsg = '',
  }) {
    return jsonEncode({
      'schemaVersion': 1,
      'appId': 'xweetgames',
      'update': {
        'latestVersion': latestVersion,
        'latestBuild': latestBuild,
        'minimumBuild': minimumBuild,
        'title': 'Xweet Games',
        'changelog': [
          'Added Arrow Escape puzzle game',
          'Added new OG BINGO game',
          'Performance improvements',
        ],
      },
      'maintenance': {'enabled': false, 'message': ''},
      'announcement': {
        'enabled': announcementEnabled,
        'message': announcementMsg,
      },
    });
  }

  test('checks remote config only once per calendar day and evaluates optional/force status', () async {
    int fetchCalls = 0;
    String currentDay = '2026-12-01';

    AppConfigService.instance.debugTodayProvider = () => currentDay;
    AppConfigService.instance.debugBuildNumberProvider = () async => 1;
    AppConfigService.instance.debugFetcher = (_) async {
      fetchCalls++;
      return sampleConfigJson(latestBuild: 2, minimumBuild: 1);
    };

    // First check today hits network and detects optional update.
    final first = await AppConfigService.instance.checkDailyConfig();
    expect(fetchCalls, equals(1));
    expect(first.isLiveFetchSuccess, isTrue);
    expect(first.status, equals(AppUpdateStatus.optional));
    expect(first.shouldShowDialog, isTrue);

    await AppConfigService.instance.markUpdateDialogShownToday();

    // Second check same day uses cache without hitting network or re-prompting.
    final second = await AppConfigService.instance.checkDailyConfig();
    expect(fetchCalls, equals(1));
    expect(second.isLiveFetchSuccess, isFalse);
    expect(second.status, equals(AppUpdateStatus.optional));
    expect(second.shouldShowDialog, isFalse);

    // Next day checks network once again and re-prompts once.
    currentDay = '2026-12-02';
    final nextDay = await AppConfigService.instance.checkDailyConfig();
    expect(fetchCalls, equals(2));
    expect(nextDay.status, equals(AppUpdateStatus.optional));
    expect(nextDay.shouldShowDialog, isTrue);
  });

  test('offline fetch failure never force-stops user even when cached config had force update', () async {
    AppConfigService.instance.debugTodayProvider = () => '2026-12-01';
    AppConfigService.instance.debugBuildNumberProvider = () async => 1;
    AppConfigService.instance.debugFetcher = (_) async =>
        sampleConfigJson(latestBuild: 2, minimumBuild: 2);

    // Day 1 online: cached with minimumBuild = 2 (force update).
    final onlineRes = await AppConfigService.instance.checkDailyConfig();
    expect(onlineRes.status, equals(AppUpdateStatus.force));
    expect(onlineRes.shouldShowDialog, isTrue);

    // Day 2 offline: fetcher fails -> shouldShowDialog must be false!
    AppConfigService.instance.debugTodayProvider = () => '2026-12-02';
    AppConfigService.instance.debugFetcher = (_) async => null;

    final offlineRes = await AppConfigService.instance.checkDailyConfig();
    expect(offlineRes.isLiveFetchSuccess, isFalse);
    expect(offlineRes.shouldShowDialog, isFalse);
    expect(offlineRes.config, isNotNull);
  });

  testWidgets('GameHubScreen shows optional update dialog once a day and dismisses cleanly', (
    WidgetTester tester,
  ) async {
    AppConfigService.instance.debugTodayProvider = () => '2026-12-01';
    AppConfigService.instance.debugBuildNumberProvider = () async => 1;
    AppConfigService.instance.debugFetcher = (_) async =>
        sampleConfigJson(latestVersion: '1.1.0', latestBuild: 2, minimumBuild: 1);

    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: const GameHubScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('UPDATE AVAILABLE'), findsOneWidget);
    expect(find.text('Xweet Games v1.1.0'), findsOneWidget);
    expect(find.text('Added Arrow Escape puzzle game'), findsOneWidget);
    expect(find.byKey(const ValueKey('app_update_later_button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('app_update_later_button')));
    await tester.pumpAndSettle();
    expect(find.text('UPDATE AVAILABLE'), findsNothing);

    // Re-mounting GameHubScreen same day must NOT pop optional dialog again.
    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: const GameHubScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('UPDATE AVAILABLE'), findsNothing);
  });

  testWidgets('GameHubScreen shows non-dismissible force update dialog when online and below minimumBuild', (
    WidgetTester tester,
  ) async {
    AppConfigService.instance.debugTodayProvider = () => '2026-12-01';
    AppConfigService.instance.debugBuildNumberProvider = () async => 1;
    AppConfigService.instance.debugFetcher = (_) async =>
        sampleConfigJson(latestVersion: '1.1.0', latestBuild: 2, minimumBuild: 2);

    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: const GameHubScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('UPDATE REQUIRED'), findsOneWidget);
    expect(find.byKey(const ValueKey('app_update_later_button')), findsNothing);
    expect(find.byKey(const ValueKey('app_update_now_button')), findsOneWidget);
  });

  testWidgets('SettingsScreen displays version update badge and opens update details dialog', (
    WidgetTester tester,
  ) async {
    AppConfigService.instance.debugTodayProvider = () => '2026-12-01';
    AppConfigService.instance.debugBuildNumberProvider = () async => 1;
    AppConfigService.instance.debugFetcher = (_) async =>
        sampleConfigJson(latestVersion: '1.1.0', latestBuild: 2, minimumBuild: 1);

    await tester.pumpWidget(
      MaterialApp(
        theme: GameTheme.lightTheme,
        home: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings_update_badge')), findsOneWidget);
    expect(find.text('UPDATE v1.1.0'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings_update_badge')));
    await tester.pumpAndSettle();

    expect(find.text('UPDATE AVAILABLE'), findsOneWidget);
    expect(find.text('Added Arrow Escape puzzle game'), findsOneWidget);
  });
}
