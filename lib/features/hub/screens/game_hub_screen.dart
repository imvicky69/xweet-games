import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xweet_games/core/constants/game_colors.dart';
import 'package:xweet_games/core/services/app_config_service.dart';
import 'package:xweet_games/core/widgets/app_update_dialog.dart';
import 'package:xweet_games/models/game_model.dart';
import 'package:xweet_games/features/hub/widgets/game_card.dart';
import 'package:xweet_games/features/hub/widgets/discover_promo_card.dart';
import 'package:xweet_games/features/hub/widgets/xweet_app_header.dart';
import 'package:xweet_games/features/settings/screens/settings_screen.dart';

class GameHubScreen extends StatefulWidget {
  const GameHubScreen({super.key});

  @override
  State<GameHubScreen> createState() => _GameHubScreenState();
}

class _GameHubScreenState extends State<GameHubScreen> {
  String? _announcementMessage;
  bool _announcementDismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAppUpdate();
    });
  }

  Future<void> _checkAppUpdate() async {
    final result = await AppConfigService.instance.checkDailyConfig();
    if (!mounted) return;

    final config = result.config;
    if (config != null &&
        config.announcement.enabled &&
        config.announcement.message.isNotEmpty) {
      setState(() {
        _announcementMessage = config.announcement.message;
      });
    }

    if (result.shouldShowDialog && config != null) {
      final isForce = result.status == AppUpdateStatus.force;
      if (!isForce) {
        await AppConfigService.instance.markUpdateDialogShownToday();
      }
      if (!mounted) return;
      await AppUpdateDialog.show(
        context: context,
        config: config,
        isForce: isForce,
      );
    }
  }

  final List<GameModel> _games = const [
    GameModel(
      id: 'wordle',
      title: 'Wordle',
      tagline: 'Daily Word & Streak Survival',
      description:
          'Solve the Game of the Day or survive consecutive rounds from 1 onward until your first miss! Live color clues and instant feedback.',
      category: GameCategory.lexical,
      icon: Icons.grid_view_rounded,
      accentColor: GameColors.signalLime,
      badgeText: 'DAILY & SURVIVAL',
      statusText: 'EXPEDITION READY',
      isPlayable: true,
    ),
    GameModel(
      id: 'tilt',
      title: 'TILT.',
      tagline: 'Architectural Stacking Arcade',
      description:
          'Stack floors from a natural swinging pendulum cable using Forge2D rigid-body dynamics. Align drops, balance center of mass, and build into the clouds!',
      category: GameCategory.arcade,
      icon: Icons.apartment_rounded,
      accentColor: Color(0xFF344D3B),
      badgeText: 'FORGE2D PHYSICS',
      statusText: 'EXPEDITION READY',
      isPlayable: true,
    ),
    GameModel(
      id: 'ladder',
      title: 'Word Ladder',
      tagline: '4-Letter Word Shift Puzzle',
      description:
          'Transform a starting word into a target word by changing one letter per move. Plan your path, discover optimal routes, and take on the Daily Challenge!',
      category: GameCategory.puzzle,
      icon: Icons.swap_vert_rounded,
      accentColor: GameColors.mist,
      badgeText: 'ONE-LETTER SHIFT',
      statusText: 'EXPEDITION READY',
      isPlayable: true,
    ),
    GameModel(
      id: 'bingo',
      title: 'BINGO',
      tagline: '5×5 Tactical Number Duel',
      description:
          'Arrange 1–25 on a secret 5×5 grid, take turns calling numbers, and race to unlock all five B-I-N-G-O lines first.',
      category: GameCategory.puzzle,
      icon: Icons.grid_on_rounded,
      accentColor: GameColors.signalLime,
      badgeText: '2P PASS & PLAY',
      statusText: 'EXPEDITION READY',
      isPlayable: true,
    ),
    GameModel(
      id: 'arrow_escape',
      title: 'Arrow Escape',
      tagline: 'Spatial Path Exit Puzzle',
      description:
          'Tap unblocked straight and multi-bend arrows to slide them off the grid. Clear the entire board across endless offline levels!',
      category: GameCategory.puzzle,
      icon: Icons.turn_right_rounded,
      accentColor: GameColors.signalLime,
      badgeText: 'LOGIC',
      statusText: 'EXPEDITION READY',
      isPlayable: true,
    ),
  ];

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOdd = _games.length % 2 != 0;

    // Build items: games + promo card in the final slot if odd count
    final List<Widget> items = [];
    for (final game in _games) {
      items.add(GameCard(game: game));
    }
    if (isOdd) {
      items.add(const DiscoverPromoCard(isHorizontal: false));
    }

    // Pair items into 2-in-a-row rows
    final List<Widget> pairedRows = [];
    for (int i = 0; i < items.length; i += 2) {
      final first = items[i];
      final second = (i + 1 < items.length) ? items[i + 1] : const SizedBox.shrink();
      pairedRows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 12),
              Expanded(child: second),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: GameColors.paper,
      body: SafeArea(
        child: Column(
          children: [
            // Editorial Header with Xweet Logo & Settings
            XweetAppHeader(onSettingsTap: () => _openSettings(context)),

            // Main Content Area
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: [
                  if (_announcementMessage != null && !_announcementDismissed)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: GameColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: GameColors.carbon, width: 1.1),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: GameColors.signalLime,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: GameColors.carbon,
                                width: 0.9,
                              ),
                            ),
                            child: const Icon(
                              Icons.campaign_rounded,
                              size: 14,
                              color: GameColors.carbon,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _announcementMessage!,
                              style: GoogleFonts.outfit(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: GameColors.carbon,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: GameColors.terrain,
                            ),
                            onPressed: () {
                              setState(() {
                                _announcementDismissed = true;
                              });
                            },
                          ),
                        ],
                      ),
                    ),

                  // Editorial Section Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'COLLECTION',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: GameColors.carbon,
                          letterSpacing: 0.2,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: GameColors.surfaceWhite,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: GameColors.borderMuted),
                        ),
                        child: Text(
                          '${_games.length} GAMES',
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: GameColors.terrain,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 2 Games in a row pairs
                  ...pairedRows,

                  // When even number of games, show dynamic promo in full-sized horizontal banner below
                  if (!isOdd) ...[
                    const DiscoverPromoCard(isHorizontal: true),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
